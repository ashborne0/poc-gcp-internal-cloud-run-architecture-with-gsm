# Optional: private DNS. The Console build skipped this step.
resource "google_dns_managed_zone" "private" {
  count = var.create_private_dns ? 1 : 0

  name       = local.n.dns_zone
  dns_name   = "${var.dns_zone_domain}."
  visibility = "private"

  private_visibility_config {
    networks {
      network_url = google_compute_network.vpc.id
    }
  }

  depends_on = [google_project_service.apis]
}

resource "google_dns_record_set" "store" {
  count = var.create_private_dns ? 1 : 0

  managed_zone = google_dns_managed_zone.private[0].name
  name         = "${var.fqdn}."
  type         = "A"
  ttl          = 300
  rrdatas      = [google_compute_address.lb.address]
}
