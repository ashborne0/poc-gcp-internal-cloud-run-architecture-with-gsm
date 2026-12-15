#!/usr/bin/env bash
# For resources that were created by hand in the Console. Use scripts/cleanup.sh for the Terraform build.
# bash scripts/cleanup-console.sh --dry-run   (shows what would be deleted, deletes nothing)
# bash scripts/cleanup-console.sh             (deletes the resources after you confirm)

set -uo pipefail

# ---- Resources to delete: change the values here only ----
PROJECT="${PROJECT_ID:-$(gcloud config get-value project 2>/dev/null)}"
[[ -n "$PROJECT" && "$PROJECT" != "(unset)" ]] || { echo "Set PROJECT_ID or run: gcloud config set project ID"; exit 1; }
REGION=asia-southeast2
ZONE=asia-southeast2-b

VM=demo-vm-test-poc
CR_FRONTEND=store-frontend
CR_BACKEND=store-backend
LB_URL_MAP=demo-ilb-store-poc
LB_FORWARDING_RULE=demo-fr-store-poc
LB_BACKEND_SERVICE=demo-bs-store-frontend-poc
LB_NEG=demo-neg-store-frontend-poc
LB_CERT=demo-cert-store-poc
LB_IP=demo-ip-store-poc
SECRET=demo-sec-store-config-poc
AR_REPO=demo-ar-store-poc
SA_FRONTEND=demo-sa-frontend-poc
SA_BACKEND=demo-sa-backend-poc
FW_IAP_SSH=demo-fw-iap-ssh-poc
FW_INTERNAL=demo-fw-allow-internal-poc
SUBNET_PROXY=demo-sub-ilb-proxy-poc
SUBNET_CLOUDRUN=demo-sub-cloudrun-poc
VPC=demo-vpc-internal-poc
# ----------------------------------------------------------

DRY_RUN=0
FAILED=()

for ARG in "$@"; do
  case "$ARG" in
    -n|--dry-run) DRY_RUN=1 ;;
    -h|--help) sed -n '2,3p' "$0"; exit 0 ;;
    *) echo "Unknown option: $ARG (use --dry-run or -n)"; exit 2 ;;
  esac
done

run() {
  local out
  if ((DRY_RUN)); then
    # Replace "delete" with "describe": it checks that the resource exists.
    if "${@/delete/describe}" --project="$PROJECT" --quiet >/dev/null 2>&1; then
      echo "WOULD DELETE  $*"
    else
      echo "SKIP          $* (not found or cannot be read)"
    fi
    return
  fi
  if out=$("$@" --project="$PROJECT" --quiet 2>&1); then
    echo "DELETED  $*"
  elif grep -qiE "not.?found|does not exist|cannot find" <<<"$out"; then
    echo "SKIP     $* (not found)"
  else
    echo "FAILED   $*"
    echo "$out" | sed 's/^/         /'
    FAILED+=("$*")
  fi
}

if ((DRY_RUN)); then
  echo "DRY RUN for project $PROJECT. Nothing will be deleted."
else
  echo "This PERMANENTLY deletes the PoC resources in project $PROJECT."
  read -r -p "Type the project ID to continue: " ANSWER
  [[ "$ANSWER" == "$PROJECT" ]] || { echo "Cancelled. Nothing was deleted."; exit 1; }
fi

run gcloud compute instances delete "$VM" --zone="$ZONE"

# The Console names the target proxy automatically, so find it first.
PROXIES=$(gcloud compute target-https-proxies list --project="$PROJECT" \
  --filter="urlMap~/${LB_URL_MAP}$" --format="value(name)")
run gcloud compute forwarding-rules delete "$LB_FORWARDING_RULE" --region="$REGION"
for P in $PROXIES; do
  run gcloud compute target-https-proxies delete "$P" --region="$REGION"
done
run gcloud compute url-maps delete "$LB_URL_MAP" --region="$REGION"
run gcloud compute backend-services delete "$LB_BACKEND_SERVICE" --region="$REGION"
run gcloud compute network-endpoint-groups delete "$LB_NEG" --region="$REGION"
run gcloud compute ssl-certificates delete "$LB_CERT" --region="$REGION"
run gcloud compute addresses delete "$LB_IP" --region="$REGION"

run gcloud run services delete "$CR_FRONTEND" --region="$REGION"
run gcloud run services delete "$CR_BACKEND" --region="$REGION"

run gcloud secrets delete "$SECRET"
run gcloud artifacts repositories delete "$AR_REPO" --location="$REGION"
run gcloud iam service-accounts delete "$SA_FRONTEND@$PROJECT.iam.gserviceaccount.com"
run gcloud iam service-accounts delete "$SA_BACKEND@$PROJECT.iam.gserviceaccount.com"

run gcloud compute firewall-rules delete "$FW_IAP_SSH"
run gcloud compute firewall-rules delete "$FW_INTERNAL"

run gcloud compute networks subnets delete "$SUBNET_PROXY" --region="$REGION"
run gcloud compute networks subnets delete "$SUBNET_CLOUDRUN" --region="$REGION"
run gcloud compute networks delete "$VPC"

if ((DRY_RUN)); then
  echo "WOULD REMOVE  key.pem cert.pem startup.sh (in the current folder)"
  echo "Dry run complete. Nothing was deleted. Run without --dry-run to delete."
  exit 0
fi
rm -f key.pem cert.pem startup.sh

if ((${#FAILED[@]})); then
  echo "${#FAILED[@]} step(s) failed:"
  printf '  %s\n' "${FAILED[@]}"
  exit 1
fi
echo "Cleanup complete."
