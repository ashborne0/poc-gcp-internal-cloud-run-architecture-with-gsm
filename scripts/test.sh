#!/usr/bin/env bash
# Smoke tests. All tests call the frontend. No test calls the backend directly.
#
#   T2  DNS name without sign-in        expect HTTP 302 (IAP redirect)        from the VM
#   T3  frontend URL with ID token      expect HTTP 200, secret_loaded true   from the VM
#   T4  frontend URL without a token    expect HTTP 403                       from the VM
#   T5  frontend URL from the internet  expect HTTP 404                       from here
#
# T1 (browser, signed in) is manual: use scripts/tunnel.sh.
# The VM tests need the role IAP-secured Tunnel User (set iap_tunnel_members).

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$ROOT/terraform"
PROJECT_ID="${PROJECT_ID:-$(sed -n 's/^[[:space:]]*project_id[[:space:]]*=[[:space:]]*"\(.*\)".*/\1/p' "$TF_DIR/terraform.tfvars" 2>/dev/null | head -n1)}"
[[ -n "$PROJECT_ID" ]] || { echo "Set PROJECT_ID or terraform/terraform.tfvars"; exit 1; }
export TF_VAR_project_id="$PROJECT_ID"

out() { terraform -chdir="$TF_DIR" output -raw "$1"; }
FE_URL="$(out frontend_url)"; LB_IP="$(out lb_ip)"; FQDN="$(out fqdn)"
VM="$(out test_vm_name)"; ZONE="$(out zone)"
[[ -n "$VM" ]] || { echo "No test VM (create_test_vm = false)."; exit 1; }

PASS=0; FAIL=0
check() { # name expected actual
  if [[ "$3" == *"$2"* ]]; then echo "PASS  $1 (expected $2, got $3)"; PASS=$((PASS+1))
  else echo "FAIL  $1 (expected $2, got $3)"; FAIL=$((FAIL+1)); fi
}
vm() {
  gcloud compute ssh "$VM" --project "$PROJECT_ID" --zone "$ZONE" --tunnel-through-iap \
    --quiet --command "$1" 2>/dev/null
}

echo "Frontend: $FE_URL"
echo "Load balancer: $FQDN -> $LB_IP"
echo

T2=$(vm "curl -k -s -o /dev/null -w '%{http_code}' --resolve $FQDN:443:$LB_IP https://$FQDN/")
check "T2 DNS name without sign-in" "302" "$T2"

T3=$(vm "TOKEN=\$(curl -s -H 'Metadata-Flavor: Google' 'http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/identity?audience=$FE_URL'); curl -s -w '\n%{http_code}' -H \"Authorization: Bearer \$TOKEN\" $FE_URL/")
check "T3 frontend with ID token (status)" "200" "$(tail -n1 <<<"$T3")"
check "T3 frontend with ID token (secret)" '"secret_loaded":true' "$(tr -d ' \n' <<<"$T3")"

T4=$(vm "curl -s -o /dev/null -w '%{http_code}' $FE_URL/")
check "T4 frontend without token" "403" "$T4"

T5=$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "$FE_URL/" || true)
check "T5 frontend from the internet" "404" "$T5"

echo
echo "Passed: $PASS  Failed: $FAIL"
exit $((FAIL > 0))
