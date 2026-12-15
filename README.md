# GCP Internal Cloud Run with Secret Manager

Run a web application on Cloud Run that only employees can reach: no public URL, one internal load balancer, employee sign-in with IAP, and a secret that stays out of the code.

`terraform apply` creates every resource. Names follow one pattern: `<prefix>-<type>-<purpose>-<suffix>`. The certificate name gets a random ending.

> **Duration**: 30 minutes
> **Level**: Intermediate

**What you will build:**

- Two Cloud Run services (`store-frontend`, `store-backend`) with ingress **Internal** and authentication required
- A regional internal Application Load Balancer with a serverless NEG and IAP
- Direct VPC egress from the frontend, and an ID token for each call to the backend
- A secret in Secret Manager that the backend reads
- A test VM with no external IP address, to run the tests

## Architecture

![architecture](img/architecture.png)

```
Employee ──(VPN / Interconnect*)──► Internal load balancer (HTTPS 443, IAP sign-in)
                                          │  serverless NEG
                                          ▼
                                   store-frontend   (ingress Internal, auth required)
                                          │  Direct VPC egress + ID token
                                          ▼
                                   store-backend    (ingress Internal, auth required)
                                          │
                              Secret Manager (Secret Accessor only)

* The PoC has no VPN. scripts/tunnel.sh simulates it with an IAP SSH tunnel through the test VM.
```

## Repository layout

```
app/
  backend/            Flask API. Returns JSON and secret_loaded.
  frontend/           Flask page. Calls the backend with an ID token.
scripts/
  startup.sh          Build the images and deploy. Has --plan-only.
  cleanup.sh          Destroy everything. Has --dry-run.
  test.sh             Smoke tests from the test VM.
  tunnel.sh           Open the app in your browser through an IAP tunnel.
  cleanup-console.sh  Delete a PoC that was built by hand in the Console.
terraform/
  versions.tf  variables.tf  main.tf  outputs.tf  terraform.tfvars.example
  network.tf  iam.tf  secrets.tf  artifact_registry.tf
  cloud_run.tf  load_balancer.tf  iap.tf  test_vm.tf  dns.tf
img/                  Architecture diagram
```

## Prerequisites

- A Google Cloud project with billing on
- `gcloud` and `terraform` (1.5 or later). `docker` too, or use `--build-tool cloudbuild`
- Roles for the person who deploys: Owner is the simplest for a PoC. Otherwise: Cloud Run Admin, Compute Network Admin, Compute Security Admin, Compute Instance Admin, Artifact Registry Admin, Secret Manager Admin, Service Account Admin, Service Usage Admin, and IAP Policy Admin
- A Google identity (or Workforce Identity Federation) for each employee who signs in
- The organization policies in the project must allow: ingress `internal`, no service account keys, no external VM IP addresses

Use Cloud Shell. It has all the tools.

## Deploy

### Step 0: Clone the repository

```bash
git clone <your-repository-url>
cd gcp-internal-cloud-run-poc
```

### Step 1: Authenticate and set the project

```bash
gcloud auth login
gcloud auth application-default login
export PROJECT_ID="project-123-hzlnqodrey"
gcloud config set project $PROJECT_ID
```

### Step 2: Check the plan

```bash
scripts/startup.sh --plan-only
```

The first run creates `terraform/terraform.tfvars`. Edit it and add the people who can sign in (`iap_members`) and who can use the SSH tunnel (`iap_tunnel_members`).

### Step 3: Deploy

```bash
scripts/startup.sh
```

The script does this, in order:

1. Enables the two APIs that Terraform needs to start.
2. Creates the APIs and the Artifact Registry repository with Terraform.
3. Builds the two images and pushes them. Terraform does not build images.
4. Runs the full `terraform plan` and `terraform apply`.

If you prefer to run Terraform yourself:

```bash
cd terraform
terraform init
terraform apply -target=google_project_service.apis -target=google_artifact_registry_repository.main
# build and push the images (see scripts/startup.sh), then:
terraform plan
terraform apply
```

### Step 4: Read the outputs

```bash
cd terraform && terraform output
```

You get `frontend_url`, `backend_url`, `lb_ip`, `fqdn`, and `tunnel_command`.

## Verify

### 1. Smoke tests (T2 to T5)

```bash
scripts/test.sh
```

| Test | Call | Expected |
| --- | --- | --- |
| T2 | DNS name from the VM, no sign-in | HTTP 302 (IAP redirect to Google sign-in) |
| T3 | Frontend URL from the VM, with ID token | HTTP 200, `Status: 200`, `"secret_loaded":true` |
| T4 | Frontend URL from the VM, no token | HTTP 403 |
| T5 | Frontend URL from the internet | HTTP 404 |

The VM tests need the role IAP-secured Tunnel User (`iap_tunnel_members`). No test calls the backend directly.

### 2. Browser test (T1)

On your laptop:

```bash
scripts/tunnel.sh
```

Follow the three steps that it prints (hosts-file line, port 443, open the page). Sign in with an account in `iap_members`.

Expected: `Status: 200` and `"secret_loaded":true`.

## From Console steps to Terraform files

| Console step | Terraform file |
| --- | --- |
| Enable the APIs | `main.tf` |
| Network, subnets, firewall rules | `network.tf` |
| Repository and images | `artifact_registry.tf`, `scripts/startup.sh` |
| Service accounts, backend Invoker role | `iam.tf` |
| Secret and Secret Accessor roles | `secrets.tf` |
| Deploy backend, deploy frontend | `cloud_run.tf` |
| Test certificate (openssl) | `load_balancer.tf` (`tls` provider) |
| NEG, backend service, URL map, proxy, IP, forwarding rule | `load_balancer.tf` |
| IAP service agent, IAP on, who can sign in | `iap.tf`, `load_balancer.tf` |
| Test VM and SSH firewall rule | `test_vm.tf`, `network.tf` |
| Private DNS (optional) | `dns.tf` |

## Cleanup

```bash
scripts/cleanup.sh --dry-run   # shows what Terraform would destroy
scripts/cleanup.sh             # destroys it after you type the project ID
```

APIs stay enabled. Roles that an administrator gave to user accounts stay. Remove the hosts-file line from your laptop, and restore the port setting:

```bash
sudo sysctl -w net.ipv4.ip_unprivileged_port_start=1024
```

**Cost:** about US$2 a day while all resources run. The load balancer is most of it. Destroy the PoC when you finish.

## Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| `already exists` during apply | Resources with the same names exist in the project (for example, from a build by hand). Run `scripts/cleanup-console.sh`, or set `suffix = "poc2"` in `terraform.tfvars`. |
| `secret_loaded` is `false` | The variable name must be `STORE_CONFIG_SECRET`. It is set in `cloud_run.tf`. |
| `Status: 403` on the page | The frontend service account has no Invoker role on the backend (`iam.tf`). |
| HTTP 403 after sign-in | The user is not in `iap_members` (role IAP-secured Web App User). |
| IAP tunnel error 4033 | The user is not in `iap_tunnel_members` (role IAP-secured Tunnel User). |
| IAP error 421 in the browser | Use port 443, not 8443. `scripts/tunnel.sh` uses 443. |
| `Cannot bind to port 443` | Run `sudo sysctl -w net.ipv4.ip_unprivileged_port_start=443` (the script prints it). |
| Subnet or VPC delete fails after destroy | Cloud Run keeps subnet addresses for some hours. Run `scripts/cleanup.sh` again later. |
| Plan error on the `iap` block | Use a provider version that supports IAP with the Google-managed client, or add `oauth2_client_id` and `oauth2_client_secret` in `load_balancer.tf`. |

## Design notes

- **Why IAP:** a browser does not send a Google ID token. With ingress Internal and authentication required, IAP is the way to sign in people. Services call each other with ID tokens.
- **Why Internal ingress:** it already allows the internal load balancer. You do not need the external load balancer option.
- **Proxy-only subnet:** it must have purpose `REGIONAL_MANAGED_PROXY`.
- **Test VM and the extra Invoker role:** `test_vm.tf` gives the VM service account (the frontend account) the Invoker role on the frontend, so that T3 can run. Set `create_test_vm = false` to remove both.
- **State:** the Terraform state holds the test certificate key and the secret value. Keep it private. Use a certificate from your CA in production.
- **Not covered:** a real VPN or Interconnect, private DNS for the corporate network (`create_private_dns` is available), a corporate certificate, monitoring.

## Resources

- [Cloud Run ingress settings](https://docs.cloud.google.com/run/docs/securing/ingress)
- [Regional internal Application Load Balancer with Cloud Run](https://docs.cloud.google.com/load-balancing/docs/l7-internal/setting-up-l7-internal-serverless)
- [Enable IAP for Cloud Run](https://docs.cloud.google.com/iap/docs/enabling-cloud-run)
- [Authenticating service-to-service](https://docs.cloud.google.com/run/docs/authenticating/service-to-service)
- [IAP TCP forwarding](https://docs.cloud.google.com/iap/docs/using-tcp-forwarding)

## License

MIT
