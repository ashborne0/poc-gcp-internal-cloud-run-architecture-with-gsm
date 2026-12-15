# Step 5: backend. Ingress Internal. Authentication required (no public Invoker role).
resource "google_cloud_run_v2_service" "backend" {
  name                = local.n.cr_backend
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_INTERNAL_ONLY"
  deletion_protection = false

  template {
    service_account = google_service_account.backend.email

    scaling {
      min_instance_count = 0
      max_instance_count = 2
    }

    containers {
      image = local.backend_image

      ports {
        container_port = 8080
      }

      # The code reads STORE_CONFIG_SECRET. The name must match exactly.
      env {
        name = "STORE_CONFIG_SECRET"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.config.secret_id
            version = google_secret_manager_secret_version.config.version
          }
        }
      }
    }
  }

  depends_on = [
    google_secret_manager_secret_iam_member.backend,
    google_artifact_registry_repository.main,
  ]
}

# Step 7: frontend. Ingress Internal. Authentication required.
# Direct VPC egress sends the call to the backend through the subnet.
resource "google_cloud_run_v2_service" "frontend" {
  name                = local.n.cr_frontend
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_INTERNAL_ONLY"
  deletion_protection = false

  template {
    service_account = google_service_account.frontend.email

    scaling {
      min_instance_count = 0
      max_instance_count = 2
    }

    vpc_access {
      egress = "ALL_TRAFFIC"
      network_interfaces {
        network    = google_compute_network.vpc.id
        subnetwork = google_compute_subnetwork.cloudrun.id
      }
    }

    containers {
      image = local.frontend_image

      ports {
        container_port = 8080
      }

      env {
        name  = "BACKEND_URL"
        value = google_cloud_run_v2_service.backend.uri
      }

      env {
        name = "STORE_CONFIG"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.config.secret_id
            version = google_secret_manager_secret_version.config.version
          }
        }
      }
    }
  }

  depends_on = [
    google_secret_manager_secret_iam_member.frontend,
    google_artifact_registry_repository.main,
  ]
}
