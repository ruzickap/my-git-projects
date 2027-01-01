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
  # Deleted project IDs can never be reused - a new date suffix (UTC) on every re-create
  gcp_project_id = "gcp-bootstrap-${terraform_data.project_id_suffix.output}"
  # Cloud Storage free tier (5 GB) is available only in us-east1, us-west1 and us-central1
  gcp_region = "us-east1"
  # Bucket names are global - a deleted bucket name can be reused, a deleted project ID can not
  gcp_state_bucket = "ruzickap-gcp-tfstate"
  # GitHub repository allowed to use the Workload Identity Federation
  github_repository = "ruzickap/my-git-projects"
  # User email address used for ownership
  my_email = "petr.ruzicka@gmail.com"
  # State prefix => principal allowed to read/write it (a missing principal fails the apply - see README)
  state_consumers = {
    "ruzickap/my-git-projects/opentofu/gcp" = google_service_account.tofu_ci.member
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
  region = local.gcp_region
}

# Billing Budget API needs a quota project - the project itself (created first)
provider "google" {
  alias                 = "billing"
  billing_project       = google_project.this.project_id
  user_project_override = true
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

# APIs of the service account project are used (quota) by tofu-ci calls to other projects too
resource "google_project_service" "this" {
  for_each = toset([
    # keep-sorted start
    "billingbudgets.googleapis.com",
    "cloudbilling.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "serviceusage.googleapis.com",
    "storage.googleapis.com",
    "sts.googleapis.com",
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
  project                     = google_project.this.project_id
  name                        = local.gcp_state_bucket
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
# Workload Identity Federation - GitHub Actions (tofu-gcp.yml)
# Outside of the managed projects - destroying them does not delete the CI identity
################################################################################

resource "google_iam_workload_identity_pool" "github" {
  project                   = google_project.this.project_id
  workload_identity_pool_id = "github"
  display_name              = "GitHub Actions"

  depends_on = [google_project_service.this]
}

# Same OIDC subjects as the AWS role: main branch and pull requests
resource "google_iam_workload_identity_pool_provider" "github" {
  project                            = google_project.this.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "my-git-projects"
  display_name                       = local.github_repository
  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
  }
  attribute_condition = "assertion.sub == 'repo:ruzickap/my-git-projects:ref:refs/heads/main' || assertion.sub == 'repo:ruzickap/my-git-projects:pull_request'"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

# Gets roles/owner in the project it manages (opentofu/gcp)
resource "google_service_account" "tofu_ci" {
  project      = google_project.this.project_id
  account_id   = "tofu-ci"
  display_name = "OpenTofu CI (${local.github_repository})"

  depends_on = [google_project_service.this]
}

resource "google_service_account_iam_member" "tofu_ci_wif" {
  service_account_id = google_service_account.tofu_ci.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${local.github_repository}"
}

# Billing link of the managed projects
resource "google_billing_account_iam_member" "tofu_ci" {
  billing_account_id = local.gcp_billing_account_id
  role               = "roles/billing.user"
  member             = google_service_account.tofu_ci.member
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

output "github_actions_auth" {
  description = "google-github-actions/auth settings for tofu-gcp.yml"
  value = {
    service_account            = google_service_account.tofu_ci.email
    workload_identity_provider = google_iam_workload_identity_pool_provider.github.name
  }
}
