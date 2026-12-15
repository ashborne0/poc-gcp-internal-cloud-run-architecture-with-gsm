# Step 10: IAP set-up.

# The IAP service agent. The Console step "gcloud beta services identity create" does the same.
resource "google_project_service_identity" "iap" {
  provider = google-beta
  project  = var.project_id
  service  = "iap.googleapis.com"

  depends_on = [google_project_service.apis]
}

# IAP calls the frontend with its own identity. The frontend needs this role for it.
resource "google_cloud_run_v2_service_iam_member" "iap_calls_frontend" {
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.frontend.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_project_service_identity.iap.email}"
}

# Who can sign in. Role: IAP-secured Web App User.
resource "google_iap_web_region_backend_service_iam_member" "users" {
  for_each = toset(var.iap_members)

  project                    = var.project_id
  region                     = var.region
  web_region_backend_service = google_compute_region_backend_service.frontend.name
  role                       = "roles/iap.httpsResourceAccessor"
  member                     = each.value
}
