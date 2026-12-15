# Step 3: the private Docker repository. scripts/startup.sh pushes the images.
resource "google_artifact_registry_repository" "main" {
  repository_id = local.n.repo
  location      = var.region
  format        = "DOCKER"
  description   = "PoC images for the internal Cloud Run build"

  depends_on = [google_project_service.apis]
}
