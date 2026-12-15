# Step 4 (part 1): one service account for each Cloud Run service. No keys.
resource "google_service_account" "frontend" {
  account_id   = local.n.sa_frontend
  display_name = "PoC frontend"

  depends_on = [google_project_service.apis]
}

resource "google_service_account" "backend" {
  account_id   = local.n.sa_backend
  display_name = "PoC backend"

  depends_on = [google_project_service.apis]
}

# Step 6: only the frontend can call the backend.
resource "google_cloud_run_v2_service_iam_member" "frontend_calls_backend" {
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.backend.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_service_account.frontend.email}"
}
