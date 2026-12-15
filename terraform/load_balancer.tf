# Step 8: test certificate (replaces the openssl command).
# The private key is stored in the Terraform state. Use a corporate CA certificate in production.
resource "tls_private_key" "lb" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_self_signed_cert" "lb" {
  private_key_pem       = tls_private_key.lb.private_key_pem
  validity_period_hours = 720
  early_renewal_hours   = 24
  dns_names             = [var.fqdn]
  allowed_uses          = ["key_encipherment", "digital_signature", "server_auth"]

  subject {
    common_name = var.fqdn
  }
}

resource "google_compute_region_ssl_certificate" "lb" {
  name_prefix = "${local.n.cert}-"
  region      = var.region
  private_key = tls_private_key.lb.private_key_pem
  certificate = tls_self_signed_cert.lb.cert_pem

  lifecycle {
    create_before_destroy = true
  }
}

# Step 9: internal load balancer.
resource "google_compute_address" "lb" {
  name         = local.n.lb_address
  region       = var.region
  subnetwork   = google_compute_subnetwork.cloudrun.id
  address_type = "INTERNAL"
  address      = var.lb_ip
}

resource "google_compute_region_network_endpoint_group" "frontend" {
  name                  = local.n.neg
  region                = var.region
  network_endpoint_type = "SERVERLESS"

  cloud_run {
    service = google_cloud_run_v2_service.frontend.name
  }
}

resource "google_compute_region_backend_service" "frontend" {
  name                  = local.n.backend_svc
  region                = var.region
  load_balancing_scheme = "INTERNAL_MANAGED"
  protocol              = "HTTP"

  backend {
    group = google_compute_region_network_endpoint_group.frontend.id
  }

  # Step 10: IAP signs in each employee. The Google-managed OAuth client is used.
  iap {
    enabled = true
  }

  depends_on = [google_project_service.apis]
}

# The URL map is the "load balancer" name in the Console.
resource "google_compute_region_url_map" "lb" {
  name            = local.n.url_map
  region          = var.region
  default_service = google_compute_region_backend_service.frontend.id
}

resource "google_compute_region_target_https_proxy" "lb" {
  name             = local.n.target_proxy
  region           = var.region
  url_map          = google_compute_region_url_map.lb.id
  ssl_certificates = [google_compute_region_ssl_certificate.lb.id]
}

resource "google_compute_forwarding_rule" "lb" {
  name                  = local.n.forwarding
  region                = var.region
  load_balancing_scheme = "INTERNAL_MANAGED"
  network               = google_compute_network.vpc.id
  subnetwork            = google_compute_subnetwork.cloudrun.id
  ip_address            = google_compute_address.lb.address
  ip_protocol           = "TCP"
  port_range            = "443"
  target                = google_compute_region_target_https_proxy.lb.id

  # The proxy-only subnet must exist first.
  depends_on = [google_compute_subnetwork.proxy_only]
}
