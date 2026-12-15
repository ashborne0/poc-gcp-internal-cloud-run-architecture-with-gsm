# Step 2: VPC, subnets, and firewall rules.
resource "google_compute_network" "vpc" {
  name                    = local.n.vpc
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"

  depends_on = [google_project_service.apis]
}

resource "google_compute_subnetwork" "cloudrun" {
  name                     = local.n.subnet_run
  region                   = var.region
  network                  = google_compute_network.vpc.id
  ip_cidr_range            = var.cloudrun_subnet_cidr
  purpose                  = "PRIVATE"
  private_ip_google_access = true
}

# The load balancer needs purpose REGIONAL_MANAGED_PROXY. Purpose PRIVATE does not work.
resource "google_compute_subnetwork" "proxy_only" {
  name          = local.n.subnet_proxy
  region        = var.region
  network       = google_compute_network.vpc.id
  ip_cidr_range = var.proxy_subnet_cidr
  purpose       = "REGIONAL_MANAGED_PROXY"
  role          = "ACTIVE"
}

resource "google_compute_firewall" "allow_internal" {
  name      = local.n.fw_internal
  network   = google_compute_network.vpc.name
  direction = "INGRESS"

  source_ranges = [var.cloudrun_subnet_cidr, var.proxy_subnet_cidr]

  allow {
    protocol = "tcp"
    ports    = ["22", "80", "443", "8080"]
  }
}

# IAP TCP forwarding comes from this Google range. Only the test VM uses it.
resource "google_compute_firewall" "iap_ssh" {
  count = var.create_test_vm ? 1 : 0

  name      = local.n.fw_iap_ssh
  network   = google_compute_network.vpc.name
  direction = "INGRESS"

  source_ranges           = ["35.235.240.0/20"]
  target_service_accounts = [google_service_account.frontend.email]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}
