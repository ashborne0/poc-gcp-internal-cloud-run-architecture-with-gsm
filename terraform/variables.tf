variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "region" {
  description = "Region for every resource."
  type        = string
  default     = "asia-southeast2"
}

variable "zone" {
  description = "Zone for the test VM."
  type        = string
  default     = "asia-southeast2-b"
}

variable "prefix" {
  description = "Name prefix. Resource names look like <prefix>-vpc-internal-<suffix>."
  type        = string
  default     = "demo"
}

variable "suffix" {
  description = "Name suffix. Change it to run a second copy in the same project."
  type        = string
  default     = "poc"
}

variable "fqdn" {
  description = "Host name that employees use. It is also the name in the test certificate."
  type        = string
  default     = "store-poc.corp.example.internal"
}

variable "cloudrun_subnet_cidr" {
  description = "Subnet for Direct VPC egress, the load balancer address, and the test VM."
  type        = string
  default     = "10.10.10.0/24"
}

variable "proxy_subnet_cidr" {
  description = "Proxy-only subnet for the regional internal Application Load Balancer."
  type        = string
  default     = "10.10.20.0/24"
}

variable "lb_ip" {
  description = "Fixed internal IP address for the load balancer. Null lets Google choose."
  type        = string
  default     = null
}

variable "image_tag" {
  description = "Tag of the two container images in Artifact Registry."
  type        = string
  default     = "v1.0.0-poc"
}

variable "secret_value" {
  description = "Test value for the secret. Do not use a real secret in a PoC."
  type        = string
  default     = "poc-test-value"
  sensitive   = true
}

variable "iap_members" {
  description = "Who can sign in through IAP, for example [\"group:employees@example.com\"]. Role: IAP-secured Web App User."
  type        = list(string)
  default     = []
}

variable "iap_tunnel_members" {
  description = "Who can open an IAP SSH tunnel to the test VM. Role: IAP-secured Tunnel User."
  type        = list(string)
  default     = []
}

variable "create_test_vm" {
  description = "Create the test VM, its SSH firewall rule, and a test-only Invoker role on the frontend."
  type        = bool
  default     = true
}

variable "create_private_dns" {
  description = "Create a private Cloud DNS zone and an A record for the fqdn. The PoC skipped this."
  type        = bool
  default     = false
}

variable "dns_zone_domain" {
  description = "Domain of the private DNS zone (without the final dot). Only used if create_private_dns is true."
  type        = string
  default     = "corp.example.internal"
}
