#!/usr/bin/env bash
# Build and deploy the PoC from zero.
#
#   scripts/startup.sh                      build images and deploy (asks before apply)
#   scripts/startup.sh --plan-only          show the plan, change nothing
#   scripts/startup.sh --yes                no questions
#   scripts/startup.sh --project my-project
#   scripts/startup.sh --skip-build         images are already in Artifact Registry
#   scripts/startup.sh --build-tool cloudbuild   build with Cloud Build (default: docker)
#
# Order: enable base APIs -> Terraform repository -> build and push images -> full apply.
# Terraform does not build images, so the build step sits between the two applies.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$ROOT/terraform"
PROJECT_ID="${PROJECT_ID:-}"
ASSUME_YES=0
PLAN_ONLY=0
SKIP_BUILD=0
BUILD_TOOL=docker

log() { printf '\n==> %s\n' "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

while (($#)); do
  case "$1" in
    --project) PROJECT_ID="${2:?--project needs a value}"; shift 2 ;;
    --yes|-y) ASSUME_YES=1; shift ;;
    --plan-only|--dry-run|-n) PLAN_ONLY=1; shift ;;
    --skip-build) SKIP_BUILD=1; shift ;;
    --build-tool) BUILD_TOOL="${2:?--build-tool needs docker or cloudbuild}"; shift 2 ;;
    -h|--help) sed -n '2,13p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) die "Unknown option: $1 (use --help)" ;;
  esac
done

[[ "$BUILD_TOOL" == docker || "$BUILD_TOOL" == cloudbuild ]] || die "--build-tool must be docker or cloudbuild"

# Read a value from terraform.tfvars, or use the default.
tfvar() {
  local v
  v=$(sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\"\(.*\)\".*/\1/p" "$TF_DIR/terraform.tfvars" 2>/dev/null | head -n1)
  echo "${v:-$2}"
}

log "Step 0: check the tools"
command -v gcloud >/dev/null || die "gcloud is not installed"
command -v terraform >/dev/null || die "terraform is not installed"
if ((!SKIP_BUILD)) && [[ "$BUILD_TOOL" == docker ]]; then
  command -v docker >/dev/null || die "docker is not installed. Use --build-tool cloudbuild"
fi
gcloud auth list --filter=status:ACTIVE --format='value(account)' | grep -q . \
  || die "No active gcloud account. Run: gcloud auth login && gcloud auth application-default login"

[[ -n "$PROJECT_ID" ]] || PROJECT_ID="$(gcloud config get-value project 2>/dev/null || true)"
[[ -n "$PROJECT_ID" && "$PROJECT_ID" != "(unset)" ]] || die "Set a project: --project ID or gcloud config set project ID"
export TF_VAR_project_id="$PROJECT_ID"
echo "Project: $PROJECT_ID"

if [[ ! -f "$TF_DIR/terraform.tfvars" ]]; then
  log "Create terraform/terraform.tfvars from the example"
  cp "$TF_DIR/terraform.tfvars.example" "$TF_DIR/terraform.tfvars"
  sed -i "s/project-123-hzlnqodrey/$PROJECT_ID/" "$TF_DIR/terraform.tfvars"
  echo "Edit terraform/terraform.tfvars to add iap_members and iap_tunnel_members."
fi

REGION="$(tfvar region asia-southeast2)"
PREFIX="$(tfvar prefix demo)"
SUFFIX="$(tfvar suffix poc)"
TAG="$(tfvar image_tag v1.0.0-poc)"
REGISTRY="$REGION-docker.pkg.dev/$PROJECT_ID/$PREFIX-ar-store-$SUFFIX"

log "Step 1: enable the APIs that Terraform needs to start"
gcloud services enable cloudresourcemanager.googleapis.com serviceusage.googleapis.com \
  --project "$PROJECT_ID"

log "Step 2: terraform init"
terraform -chdir="$TF_DIR" init -input=false

if ((PLAN_ONLY)); then
  log "Plan only: terraform plan"
  terraform -chdir="$TF_DIR" plan -input=false
  echo; echo "Plan only. Nothing was changed."
  exit 0
fi

confirm() {
  ((ASSUME_YES)) && return 0
  read -r -p "$1 [y/N] " a
  [[ "$a" == y || "$a" == Y ]] || die "Cancelled."
}

log "Step 3: create the APIs and the Artifact Registry repository"
confirm "Create the repository in project $PROJECT_ID?"
terraform -chdir="$TF_DIR" apply -input=false -auto-approve \
  -target=google_project_service.apis \
  -target=google_artifact_registry_repository.main

if ((SKIP_BUILD)); then
  log "Step 4: skip the image build"
else
  log "Step 4: build and push the images ($BUILD_TOOL)"
  [[ "$BUILD_TOOL" == docker ]] && gcloud auth configure-docker "$REGION-docker.pkg.dev" --quiet
  for APP in backend frontend; do
    IMAGE="$REGISTRY/store-$APP:$TAG"
    if [[ "$BUILD_TOOL" == docker ]]; then
      docker build --platform linux/amd64 -t "$IMAGE" "$ROOT/app/$APP"
      docker push "$IMAGE"
    else
      gcloud builds submit "$ROOT/app/$APP" --tag "$IMAGE" --project "$PROJECT_ID"
    fi
  done
fi

log "Step 5: terraform plan"
terraform -chdir="$TF_DIR" plan -input=false -out=tfplan

log "Step 6: terraform apply"
confirm "Apply this plan?"
terraform -chdir="$TF_DIR" apply -input=false tfplan
rm -f "$TF_DIR/tfplan"

log "Done"
terraform -chdir="$TF_DIR" output
cat <<MSG

Next:
  scripts/test.sh      run the smoke tests from the test VM
  scripts/tunnel.sh    open the app in your browser through an IAP tunnel
  scripts/cleanup.sh   remove everything (use --dry-run first)
MSG
