# Step 11: test VM without an external IP address. It is a test tool, not part of the design.
resource "google_compute_instance" "test" {
  count = var.create_test_vm ? 1 : 0

  name         = local.n.vm
  zone         = var.zone
  machine_type = "e2-micro"

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 10
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.cloudrun.id
    # No access_config block: the VM has no external IP address.
  }

  service_account {
    email  = google_service_account.frontend.email
    scopes = ["cloud-platform"]
  }

  shielded_instance_config {
    enable_secure_boot = true
  }

  depends_on = [google_project_service.apis]
}

# Test 3 needs this role so that the VM can call the frontend URL with an ID token.
# It is for the PoC only. Set create_test_vm = false to remove the VM and this role.
resource "google_cloud_run_v2_service_iam_member" "test_vm_calls_frontend" {
  count = var.create_test_vm ? 1 : 0

  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.frontend.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_service_account.frontend.email}"
}

# Who can open the IAP SSH tunnel to the VM. Role: IAP-secured Tunnel User.
resource "google_iap_tunnel_instance_iam_member" "tunnel_users" {
  for_each = var.create_test_vm ? toset(var.iap_tunnel_members) : toset([])

  project  = var.project_id
  zone     = var.zone
  instance = google_compute_instance.test[0].name
  role     = "roles/iap.tunnelResourceAccessor"
  member   = each.value
}
