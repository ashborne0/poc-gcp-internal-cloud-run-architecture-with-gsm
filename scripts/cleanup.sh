#!/usr/bin/env bash
# Remove everything that Terraform created.
#
#   scripts/cleanup.sh --dry-run   show what would be destroyed, change nothing
#   scripts/cleanup.sh             destroy after you type the project ID
#   scripts/cleanup.sh --yes       destroy without questions
#
# For a PoC that you built by hand in the Console, use scripts/cleanup-console.sh.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$ROOT/terraform"
PROJECT_ID="${PROJECT_ID:-}"
DRY_RUN=0
ASSUME_YES=0

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

while (($#)); do
  case "$1" in
    --project) PROJECT_ID="${2:?--project needs a value}"; shift 2 ;;
    -n|--dry-run) DRY_RUN=1; shift ;;
    -y|--yes) ASSUME_YES=1; shift ;;
    -h|--help) sed -n '2,8p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) die "Unknown option: $1 (use --help)" ;;
  esac
done

command -v terraform >/dev/null || die "terraform is not installed"
[[ -d "$TF_DIR/.terraform" ]] || terraform -chdir="$TF_DIR" init -input=false

if [[ -z "$PROJECT_ID" ]]; then
  PROJECT_ID="$(sed -n 's/^[[:space:]]*project_id[[:space:]]*=[[:space:]]*"\(.*\)".*/\1/p' "$TF_DIR/terraform.tfvars" 2>/dev/null | head -n1)"
fi
[[ -n "$PROJECT_ID" ]] || die "Project not found. Use --project ID"
export TF_VAR_project_id="$PROJECT_ID"

if ((DRY_RUN)); then
  echo "DRY RUN for project $PROJECT_ID. Nothing will be destroyed."
  terraform -chdir="$TF_DIR" plan -destroy -input=false
  echo; echo "Dry run complete. Run without --dry-run to destroy."
  exit 0
fi

echo "This PERMANENTLY destroys the PoC resources in project $PROJECT_ID."
if ((!ASSUME_YES)); then
  read -r -p "Type the project ID to continue: " ANSWER
  [[ "$ANSWER" == "$PROJECT_ID" ]] || die "Cancelled. Nothing was destroyed."
fi

terraform -chdir="$TF_DIR" destroy -input=false -auto-approve
rm -f "$TF_DIR/tfplan"
echo
echo "Cleanup complete."
echo "APIs stay enabled (disable_on_destroy = false). Roles that an administrator gave to user accounts stay."
echo "Remove the hosts-file line and port setting from your laptop if you used scripts/tunnel.sh."
