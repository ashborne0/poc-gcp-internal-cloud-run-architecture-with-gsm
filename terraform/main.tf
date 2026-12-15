# Every name follows one pattern: <prefix>-<type>-<purpose>-<suffix>.
locals {
  n = {
    vpc          = "${var.prefix}-vpc-internal-${var.suffix}"
    subnet_run   = "${var.prefix}-sub-cloudrun-${var.suffix}"
    subnet_proxy = "${var.prefix}-sub-ilb-proxy-${var.suffix}"
    fw_internal  = "${var.prefix}-fw-allow-internal-${var.suffix}"
    fw_iap_ssh   = "${var.prefix}-fw-iap-ssh-${var.suffix}"
    repo         = "${var.prefix}-ar-store-${var.suffix}"
    sa_frontend  = "${var.prefix}-sa-frontend-${var.suffix}"
    sa_backend   = "${var.prefix}-sa-backend-${var.suffix}"
    secret       = "${var.prefix}-sec-store-config-${var.suffix}"
    neg          = "${var.prefix}-neg-store-frontend-${var.suffix}"
    backend_svc  = "${var.prefix}-bs-store-frontend-${var.suffix}"
    url_map      = "${var.prefix}-ilb-store-${var.suffix}"
    target_proxy = "${var.prefix}-thp-store-${var.suffix}"
    forwarding   = "${var.prefix}-fr-store-${var.suffix}"
    lb_address   = "${var.prefix}-ip-store-${var.suffix}"
    cert         = "${var.prefix}-cert-store-${var.suffix}"
    vm           = "${var.prefix}-vm-test-${var.suffix}"
    dns_zone     = "${var.prefix}-zone-store-${var.suffix}"
    cr_frontend  = "store-frontend"
    cr_backend   = "store-backend"
  }

  registry_path  = "${var.region}-docker.pkg.dev/${var.project_id}/${local.n.repo}"
  frontend_image = "${local.registry_path}/store-frontend:${var.image_tag}"
  backend_image  = "${local.registry_path}/store-backend:${var.image_tag}"
}

# Step 1: enable the APIs.
resource "google_project_service" "apis" {
  for_each = toset([
    "artifactregistry.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "compute.googleapis.com",
    "dns.googleapis.com",
    "iam.googleapis.com",
    "iap.googleapis.com",
    "run.googleapis.com",
    "secretmanager.googleapis.com",
    "serviceusage.googleapis.com",
  ])

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}
