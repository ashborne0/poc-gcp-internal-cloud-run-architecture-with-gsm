output "frontend_url" {
  description = "Cloud Run URL of the frontend (reachable only from inside the VPC)."
  value       = google_cloud_run_v2_service.frontend.uri
}

output "backend_url" {
  description = "Cloud Run URL of the backend (reachable only from inside the VPC)."
  value       = google_cloud_run_v2_service.backend.uri
}

output "lb_ip" {
  description = "Internal IP address of the load balancer."
  value       = google_compute_address.lb.address
}

output "fqdn" {
  description = "Host name for employees."
  value       = var.fqdn
}

output "artifact_registry_path" {
  description = "Docker repository path. Used by scripts/startup.sh."
  value       = local.registry_path
}

output "iap_service_agent" {
  description = "IAP service agent. It has the Invoker role on the frontend."
  value       = google_project_service_identity.iap.email
}

output "test_vm_name" {
  description = "Test VM name (empty if create_test_vm is false)."
  value       = var.create_test_vm ? google_compute_instance.test[0].name : ""
}

output "zone" {
  value = var.zone
}

output "tunnel_command" {
  description = "Command for the browser test (run on your laptop)."
  value       = var.create_test_vm ? "gcloud compute ssh ${local.n.vm} --project=${var.project_id} --zone=${var.zone} --tunnel-through-iap -- -N -L 443:${google_compute_address.lb.address}:443" : ""
}
