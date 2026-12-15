#!/usr/bin/env bash
# Open the app in your browser without a VPN: IAP SSH tunnel through the test VM.
# Run it on your laptop (not in Cloud Shell). Keep the terminal open.
#
# Needs: gcloud on the laptop, role IAP-secured Tunnel User, role IAP-secured Web App User.
# Linux: a normal user cannot open port 443 by default. This script tells you how.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$ROOT/terraform"
PROJECT_ID="${PROJECT_ID:-$(sed -n 's/^[[:space:]]*project_id[[:space:]]*=[[:space:]]*"\(.*\)".*/\1/p' "$TF_DIR/terraform.tfvars" | head -n1)}"
export TF_VAR_project_id="$PROJECT_ID"
out() { terraform -chdir="$TF_DIR" output -raw "$1"; }

FQDN="$(out fqdn)"; LB_IP="$(out lb_ip)"; VM="$(out test_vm_name)"; ZONE="$(out zone)"
[[ -n "$VM" ]] || { echo "No test VM (create_test_vm = false)."; exit 1; }

cat <<MSG
1. Add this line to /etc/hosts (Windows: C:\\Windows\\System32\\drivers\\etc\\hosts):
     127.0.0.1 $FQDN
2. Linux only, until you finish:
     sudo sysctl -w net.ipv4.ip_unprivileged_port_start=443
   Restore it later with:
     sudo sysctl -w net.ipv4.ip_unprivileged_port_start=1024
3. Open https://$FQDN (no port number), accept the certificate warning, and sign in.
   Expected: "Status: 200" and "secret_loaded":true

Starting the tunnel. Press Ctrl+C to stop.
MSG

exec gcloud compute ssh "$VM" --project "$PROJECT_ID" --zone "$ZONE" --tunnel-through-iap \
  -- -N -L "443:$LB_IP:443"
