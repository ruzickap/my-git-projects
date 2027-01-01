terraform {
  # Bucket and the access of tofu-ci to this prefix are managed by opentofu/gcp-bootstrap
  backend "gcs" {
    bucket = "ruzickap-gcp-tfstate"
    prefix = "ruzickap/my-git-projects/opentofu/gcp"
  }
  encryption {
    key_provider "pbkdf2" "main" {
      passphrase = var.opentofu_encryption_passphrase
    }
    method "aes_gcm" "main" {
      keys = key_provider.pbkdf2.main
    }
    state {
      method   = method.aes_gcm.main
      enforced = true
    }
    plan {
      method   = method.aes_gcm.main
      enforced = true
    }
  }
  required_version = "~> 1.12"
  required_providers {
    # keep-sorted start block=yes
    google = {
      source  = "hashicorp/google"
      version = "8.12.0"
    }
    http = {
      source  = "hashicorp/http"
      version = "3.6.3"
    }
    # keep-sorted end
  }
}

locals {
  # keep-sorted start
  # Billing account of petr.ruzicka@gmail.com (gcloud billing accounts list)
  gcp_billing_account_id = "01AB39-0B0673-D7C4A4"
  # Deleted project IDs can never be reused - a new date suffix (UTC) on every re-create
  gcp_project_id = "gcp-vm-${terraform_data.project_id_suffix.output}"
  # Free tier e2-micro is available only in us-west1, us-central1 and us-east1
  gcp_region = "us-east1"
  gcp_zone   = "us-east1-b"
  # User email address used for ownership
  my_email = "petr.ruzicka@gmail.com"
  # VM user with the public SSH keys of this GitHub user
  ssh_user = "ruzickap"
  # CI service account of tofu-gcp.yml, managed by opentofu/gcp-bootstrap
  # shortcut: hardcoded, update it from the github_actions_auth output after each re-create of opentofu/gcp-bootstrap
  tofu_ci_member = "serviceAccount:tofu-ci@gcp-bootstrap-2701011321.iam.gserviceaccount.com"
  # keep-sorted end
  labels = {
    managed-by = "opentofu"
    owner      = replace(replace(local.my_email, "@", "_at_"), ".", "_")
    repository = "ruzickap_my-git-projects"
  }
}

variable "opentofu_encryption_passphrase" {
  description = "OpenTofu state and plan encryption passphrase (TF_VAR_opentofu_encryption_passphrase from fnox.toml)"
  type        = string
  ephemeral   = true
  sensitive   = true
}

provider "google" {
  region = local.gcp_region
  zone   = local.gcp_zone
}

################################################################################
# Project
################################################################################

resource "terraform_data" "project_id_suffix" {
  input = formatdate("YYMMDDhhmm", plantimestamp())

  lifecycle {
    ignore_changes = [input]
  }
}

# Service accounts can not create projects without an organization - the first apply runs locally as a user
# trivy:ignore:GCP-0079 Personal project - default Admin Activity audit logs are enough, Data Access logs are charged
resource "google_project" "this" {
  # checkov:skip=CKV2_GCP_5:Personal project - default Admin Activity audit logs are enough, Data Access logs are charged
  name                = local.gcp_project_id
  project_id          = local.gcp_project_id
  billing_account     = local.gcp_billing_account_id
  auto_create_network = false
  deletion_policy     = "DELETE"
  labels              = local.labels
}

resource "google_project_service" "this" {
  for_each = toset([
    # keep-sorted start
    "cloudbilling.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "compute.googleapis.com",
    "iap.googleapis.com",
    "serviceusage.googleapis.com",
    # keep-sorted end
  ])
  project            = google_project.this.project_id
  service            = each.value
  disable_on_destroy = false
}

################################################################################
# Network - no external IPv4 (charged even on the free tier VM), external IPv6 is free
################################################################################

resource "google_compute_network" "this" {
  project                 = google_project.this.project_id
  name                    = "vpc"
  auto_create_subnetworks = false

  depends_on = [google_project_service.this]
}

# trivy:ignore:GCP-0029 VPC Flow Logs are charged (Vended Logs) - not in the free tier
# trivy:ignore:GCP-0076 VPC Flow Logs are charged (Vended Logs) - not in the free tier
resource "google_compute_subnetwork" "this" {
  # checkov:skip=CKV_GCP_26:VPC Flow Logs are charged (Vended Logs) - not in the free tier
  project                    = google_project.this.project_id
  name                       = "subnet-${local.gcp_region}"
  network                    = google_compute_network.this.id
  ip_cidr_range              = "10.0.0.0/24"
  stack_type                 = "IPV4_IPV6"
  ipv6_access_type           = "EXTERNAL"
  private_ip_google_access   = true
  private_ipv6_google_access = "ENABLE_OUTBOUND_VM_ACCESS_TO_GOOGLE"
}

# SSH backup without IPv6 - IAP TCP forwarding (free), see the ssh_command_iap output
resource "google_compute_firewall" "allow_iap_ssh" {
  project       = google_project.this.project_id
  name          = "allow-iap-ssh"
  network       = google_compute_network.this.id
  direction     = "INGRESS"
  source_ranges = ["35.235.240.0/20"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

# SSH over the external IPv6 - key authentication only (Debian GCE image has no passwords)
# trivy:ignore:GCP-0027 Personal VM - SSH with GitHub keys from any IPv6, no fixed client IPv6 range
# trivy:ignore:GCP-0071 Personal VM - SSH with GitHub keys from any IPv6, no fixed client IPv6 range
# trivy:ignore:GCP-0073 Custom VPC (auto_create_network = false) - this is not a default firewall rule
resource "google_compute_firewall" "allow_ipv6_ssh" {
  # checkov:skip=CKV_GCP_2:Personal VM - SSH with GitHub keys from any IPv6, no fixed client IPv6 range
  project       = google_project.this.project_id
  name          = "allow-ipv6-ssh"
  network       = google_compute_network.this.id
  direction     = "INGRESS"
  source_ranges = ["::/0"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

################################################################################
# VM - Compute Engine free tier: 1x e2-micro + 30 GB pd-standard in us-west1 / us-central1 / us-east1
################################################################################

# Public SSH keys of the GitHub user - a key change on GitHub updates the VM metadata in place
data "http" "github_ssh_keys" {
  url = "https://github.com/${local.ssh_user}.keys"

  lifecycle {
    postcondition {
      condition     = self.status_code == 200 && trimspace(self.response_body) != "" && alltrue([for key in split("\n", trimspace(self.response_body)) : can(regex("^(ssh-|ecdsa-|sk-)", trimspace(key)))])
      error_message = "No valid SSH keys from ${self.url} (HTTP ${self.status_code}) - the VM would lose all SSH access"
    }
  }
}

# trivy:ignore:GCP-0033 Personal VM - Google-managed disk encryption is sufficient, Cloud KMS key is charged
# trivy:ignore:GCP-0036 OS Login ignores the ssh-keys metadata - the GitHub keys are used instead
resource "google_compute_instance" "this" {
  # checkov:skip=CKV_GCP_38:Personal VM - Google-managed disk encryption is sufficient, CSEK not needed
  project      = google_project.this.project_id
  name         = "vm01"
  machine_type = "e2-micro"
  labels       = local.labels

  boot_disk {
    initialize_params {
      image  = "debian-cloud/debian-13"
      size   = 30
      type   = "pd-standard"
      labels = local.labels
    }
  }

  # No access_config = no external IPv4
  network_interface {
    subnetwork = google_compute_subnetwork.this.id
    stack_type = "IPV4_IPV6"
    ipv6_access_config {
      network_tier = "PREMIUM"
    }
  }

  # OS Login ignores the ssh-keys metadata - the guest agent creates the user (with sudo) from it
  metadata = {
    block-project-ssh-keys = "TRUE"
    enable-oslogin         = "FALSE"
    ssh-keys               = join("\n", [for key in split("\n", trimspace(data.http.github_ssh_keys.response_body)) : "${local.ssh_user}:${trimspace(key)}"])
    # Runs on every boot - SSHGuard blocks SSH brute-force sources (nftables), IAP range must never be blocked
    # Block the whole /64 - one IPv6 attacker owns at least a /64
    startup-script = <<-EOT
      #!/usr/bin/env bash
      set -euo pipefail
      if ! dpkg -s sshguard > /dev/null 2>&1; then
        apt-get update -q
        DEBIAN_FRONTEND=noninteractive apt-get install -y -q sshguard
      fi
      grep -q '^IPV6_SUBNET=64$' /etc/sshguard/sshguard.conf || echo 'IPV6_SUBNET=64' >> /etc/sshguard/sshguard.conf
      printf '%s\n' 127.0.0.0/8 ::1/128 ${join(" ", google_compute_firewall.allow_iap_ssh.source_ranges)} > /etc/sshguard/whitelist
      systemctl restart sshguard
    EOT
  }

  shielded_instance_config {
    enable_integrity_monitoring = true
    enable_secure_boot          = true
    enable_vtpm                 = true
  }

  lifecycle {
    precondition {
      condition     = contains(["us-west1", "us-central1", "us-east1"], local.gcp_region)
      error_message = "Region \"${local.gcp_region}\" is not in the Compute Engine free tier (us-west1, us-central1, us-east1)"
    }
  }
}

################################################################################
# CI access - tofu-ci and its Workload Identity Federation live in opentofu/gcp-bootstrap
################################################################################

# trivy:ignore:GCP-0007 CI manages the whole project (like AdministratorAccess of the AWS CI role)
resource "google_project_iam_member" "tofu_ci_owner" {
  # checkov:skip=CKV_GCP_42:CI manages the whole project (like AdministratorAccess of the AWS CI role)
  # checkov:skip=CKV_GCP_49:CI manages the whole project (like AdministratorAccess of the AWS CI role)
  # checkov:skip=CKV_GCP_117:CI manages the whole project (like AdministratorAccess of the AWS CI role)
  project = google_project.this.project_id
  role    = "roles/owner"
  member  = local.tofu_ci_member
}

output "ssh_command" {
  description = "SSH to the VM over IPv6"
  value       = "ssh ${local.ssh_user}@${google_compute_instance.this.network_interface[0].ipv6_access_config[0].external_ipv6}"
}

# Without IPv6 - own SSH key through IAP (gcloud compute ssh would add its own keys to the metadata)
output "ssh_command_iap" {
  description = "SSH to the VM through IAP (without IPv6)"
  value       = "ssh -o ProxyCommand='gcloud compute start-iap-tunnel ${google_compute_instance.this.name} 22 --listen-on-stdin --project ${google_project.this.project_id} --zone ${google_compute_instance.this.zone}' ${local.ssh_user}@${google_compute_instance.this.name}"
}
