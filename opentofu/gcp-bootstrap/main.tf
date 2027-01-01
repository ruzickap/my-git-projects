terraform {
  # Local state (terraform.tfstate, ignored by git) - the bucket below stores the state of the other code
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
    google = {
      source  = "hashicorp/google"
      version = "8.12.0"
    }
  }
}

locals {
  # keep-sorted start
  # Billing account of petr.ruzicka@gmail.com (gcloud billing accounts list)
  gcp_billing_account_id = "01AB39-0B0673-D7C4A4"
  gcp_project_id         = "ruzickap-gcp-tfstate"
  # Cloud Storage free tier (5 GB) is available only in us-east1, us-west1 and us-central1
  gcp_region = "us-east1"
  # User email address used for ownership
  my_email = "petr.ruzicka@gmail.com"
  # State prefix => principal allowed to read/write it (the principal must exist before it is added here)
  state_consumers = {
    "ruzickap/my-git-projects/opentofu/gcp" = "serviceAccount:tofu-ci@ruzickap-my-gcp.iam.gserviceaccount.com"
  }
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
  project = local.gcp_project_id
  region  = local.gcp_region
}

# Billing Budget API needs a quota project - the project itself (created first)
provider "google" {
  alias                 = "billing"
  billing_project       = local.gcp_project_id
  user_project_override = true
}

################################################################################
# Project
################################################################################

# deletion_policy DELETE for `mise run destroy` - the bucket (force_destroy = false) is deleted first and refuses it while not empty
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
    "billingbudgets.googleapis.com",
    "cloudbilling.googleapis.com",
    "storage.googleapis.com",
    # keep-sorted end
  ])
  project            = google_project.this.project_id
  service            = each.value
  disable_on_destroy = false
}

################################################################################
# Cloud Storage Bucket - OpenTofu State Files
################################################################################

# Free tier: 5 GB-months, 5,000 Class A + 50,000 Class B operations per month (us-east1, us-west1, us-central1)
# trivy:ignore:GCP-0066 Personal account - Google-managed encryption key is sufficient, Cloud KMS key is charged
# trivy:ignore:GCP-0077 Personal account - access logging not needed for state bucket
resource "google_storage_bucket" "opentofu_state" {
  # checkov:skip=CKV_GCP_62:Personal account - access logging not needed for state bucket
  name                        = local.gcp_project_id
  location                    = upper(local.gcp_region)
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false
  labels                      = local.labels

  versioning {
    enabled = true
  }

  # Versioning keeps the old state files - soft delete would only add (charged) storage
  soft_delete_policy {
    retention_duration_seconds = 0
  }

  lifecycle_rule {
    condition {
      days_since_noncurrent_time = 90
    }
    action {
      type = "Delete"
    }
  }

  lifecycle {
    precondition {
      condition     = contains(["us-west1", "us-central1", "us-east1"], local.gcp_region)
      error_message = "Region \"${local.gcp_region}\" is not in the Cloud Storage free tier (us-west1, us-central1, us-east1)"
    }
  }

  depends_on = [google_project_service.this]
}

# Each consumer can read/write only its own prefix (+ list the bucket, needed by the gcs backend)
resource "google_storage_bucket_iam_member" "state_consumers" {
  for_each = local.state_consumers
  bucket   = google_storage_bucket.opentofu_state.name
  role     = "roles/storage.objectUser"
  member   = each.value

  condition {
    title      = "prefix-${replace(each.key, "/", "-")}"
    expression = "resource.type == \"storage.googleapis.com/Bucket\" || resource.name.startsWith(\"projects/_/buckets/${google_storage_bucket.opentofu_state.name}/objects/${each.key}/\")"
  }
}

################################################################################
# Budget - Cost Alert (Budgets are free)
################################################################################

# Whole billing account - any actual cost means something is outside of the free tier
resource "google_billing_budget" "monthly" {
  provider        = google.billing
  billing_account = local.gcp_billing_account_id
  display_name    = "monthly-account-budget"

  amount {
    specified_amount {
      units = "1"
    }
  }

  threshold_rules {
    threshold_percent = 0.01
  }

  depends_on = [google_project_service.this]
}

output "bucket_name" {
  description = "Cloud Storage bucket for OpenTofu state files"
  value       = google_storage_bucket.opentofu_state.name
}
