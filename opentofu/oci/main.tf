terraform {
  backend "s3" {
    bucket       = "ruzickap-my-git-projects-opentofu-state-files"
    key          = "ruzickap-my-git-projects-opentofu-oci.tfstate"
    use_lockfile = true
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
    oci = {
      source  = "oracle/oci"
      version = "9.16.0"
    }
  }
}

locals {
  # keep-sorted start
  # User email address used for ownership
  my_email = "petr.ruzicka@gmail.com"
  # OCI API key auth (not secrets) - the private key comes from OCI_PRIVATE_KEY (fnox.toml)
  oci_fingerprint  = "59:24:27:85:52:62:a2:39:16:d4:25:85:05:8d:61:3c"
  oci_region       = "eu-frankfurt-1"
  oci_tenancy_ocid = "ocid1.tenancy.oc1..aaaaaaaaim45jmjy2ne6opt7mj63ketzhvyazvs34fioepeab4hkbw4i5meq"
  oci_user_ocid    = "ocid1.user.oc1..aaaaaaaarptmwykqlfum47y4tevmtef2x2yd4hib5gra7vmh5wxapi4vl7la"
  # Object Storage bucket name for OpenTofu state files
  state_bucket_name = "ruzickap-my-git-projects-opentofu-state-files"
  # keep-sorted end
}

variable "opentofu_encryption_passphrase" {
  description = "OpenTofu state and plan encryption passphrase (TF_VAR_opentofu_encryption_passphrase from fnox.toml)"
  type        = string
  ephemeral   = true
  sensitive   = true
}

# Private key from the OCI_PRIVATE_KEY environment variable (fnox.toml) - one line, the provider converts literal \n to line breaks
provider "oci" {
  fingerprint  = local.oci_fingerprint
  region       = local.oci_region
  tenancy_ocid = local.oci_tenancy_ocid
  user_ocid    = local.oci_user_ocid
}

data "oci_objectstorage_namespace" "this" {
  compartment_id = local.oci_tenancy_ocid
}

data "oci_identity_region_subscriptions" "this" {
  tenancy_id = local.oci_tenancy_ocid
}

################################################################################
# Object Storage Bucket - OpenTofu State Files
################################################################################

# Always Free (home region only): 20 GB Standard + Infrequent Access + Archive, 50,000 API requests/month
# Private by default, encrypted with Oracle-managed keys (KMS key not needed for a personal account)
resource "oci_objectstorage_bucket" "opentofu_state" {
  # checkov:skip=CKV_OCI_9:Personal account - Oracle-managed encryption key is sufficient, KMS key not needed
  # checkov:skip=CKV_OCI_7:Personal account - object events not needed for state bucket
  compartment_id = local.oci_tenancy_ocid
  namespace      = data.oci_objectstorage_namespace.this.namespace
  name           = local.state_bucket_name
  access_type    = "NoPublicAccess"
  auto_tiering   = "Disabled"
  storage_tier   = "Standard"
  versioning     = "Enabled"
  freeform_tags = {
    managed-by = "opentofu"
    owner      = local.my_email
    repository = "https://github.com/ruzickap/my-git-projects/tree/main/opentofu/oci"
  }
  # Destroy the bucket before the S3 key - a failed delete (bucket not empty) keeps the key for its users
  depends_on = [oci_identity_customer_secret_key.opentofu_state]

  lifecycle {
    precondition {
      condition     = contains([for r in data.oci_identity_region_subscriptions.this.region_subscriptions : r.region_name if r.is_home_region], local.oci_region)
      error_message = "Region \"${local.oci_region}\" is not the home region of the tenancy - Always Free Object Storage is available only there"
    }
  }
}

# Object Storage service needs permission to run the lifecycle rules
resource "oci_identity_policy" "objectstorage_lifecycle" {
  compartment_id = local.oci_tenancy_ocid
  name           = "objectstorage-lifecycle-${local.oci_region}"
  description    = "Allow Object Storage to run lifecycle policies (${local.state_bucket_name})"
  statements     = ["Allow service objectstorage-${local.oci_region} to manage object-family in tenancy"]
}

resource "oci_objectstorage_object_lifecycle_policy" "opentofu_state" {
  namespace = oci_objectstorage_bucket.opentofu_state.namespace
  bucket    = oci_objectstorage_bucket.opentofu_state.name

  rules {
    name        = "abort-incomplete-multipart"
    action      = "ABORT"
    target      = "multipart-uploads"
    is_enabled  = true
    time_amount = 7
    time_unit   = "DAYS"
  }

  rules {
    name        = "expire-noncurrent-versions"
    action      = "DELETE"
    target      = "previous-object-versions"
    is_enabled  = true
    time_amount = 90
    time_unit   = "DAYS"
  }

  depends_on = [oci_identity_policy.objectstorage_lifecycle]
}

################################################################################
# Customer Secret Key - S3 compatible API access (OpenTofu "s3" backend)
################################################################################

# Max. 2 keys per user; the secret is only returned on create and stays in the encrypted state
resource "oci_identity_customer_secret_key" "opentofu_state" {
  display_name = "opentofu-state-s3-backend"
  user_id      = local.oci_user_ocid
}

################################################################################
# GitHub Actions OIDC - Workload Identity Federation (GitHub JWT -> OCI RPST)
################################################################################

data "oci_identity_domains" "default" {
  compartment_id = local.oci_tenancy_ocid
  type           = "DEFAULT"
}

locals {
  identity_domain_url = one(data.oci_identity_domains.default.domains).url
}

# OAuth client allowed to call the token exchange - no admin roles, RPST permissions come only from IAM policies
resource "oci_identity_domains_app" "github_actions" {
  idcs_endpoint   = local.identity_domain_url
  display_name    = "github-actions-token-exchange"
  description     = "GitHub Actions OIDC token exchange (Workload Identity Federation) - https://github.com/ruzickap/my-git-projects/tree/main/opentofu/oci"
  schemas         = ["urn:ietf:params:scim:schemas:oracle:idcs:App"]
  active          = true
  client_type     = "confidential"
  is_oauth_client = true
  allowed_grants  = ["client_credentials"]

  based_on_template {
    value = "CustomWebAppTemplateId"
  }
}

# One trust per issuer in a domain - shared by all ruzickap repositories, the IAM policies select the repository
resource "oci_identity_domains_identity_propagation_trust" "github_actions" {
  idcs_endpoint          = local.identity_domain_url
  name                   = "github-actions"
  description            = "GitHub Actions OIDC tokens of the ruzickap repositories"
  schemas                = ["urn:ietf:params:scim:schemas:oracle:idcs:IdentityPropagationTrust"]
  type                   = "JWT"
  issuer                 = "https://token.actions.githubusercontent.com"
  public_key_endpoint    = "https://token.actions.githubusercontent.com/.well-known/jwks"
  active                 = true
  subject_type           = "Resource"
  allow_impersonation    = true
  impersonating_resource = "github_actions"
  # IAM policies select the repository with request.principal.ext_repository
  claim_propagations = ["ext_repository"]
  oauth_clients      = [oci_identity_domains_app.github_actions.name]

  claim_validations {
    name  = "repository_owner"
    value = "ruzickap"
  }

  # Only tokens requested for OCI - a GitHub token issued for another service is rejected
  claim_validations {
    name  = "aud"
    value = "https://cloud.oracle.com"
  }
}

# ruzickap/my-oci-infra (OKE) - no IAM permissions, so the workflows can not raise their own privileges
# inspect (not read) all-resources - no access to secret contents or objects outside the managed families
resource "oci_identity_policy" "github_actions_my_oci_infra" {
  compartment_id = local.oci_tenancy_ocid
  name           = "github-actions-ruzickap-my-oci-infra"
  description    = "GitHub Actions of ruzickap/my-oci-infra (OIDC token exchange)"
  statements = [
    for permission in ["inspect all-resources", "manage cluster-family", "manage instance-family", "manage virtual-network-family", "manage volume-family"] :
    "Allow any-user to ${permission} in tenancy where all {request.principal.type = 'identityfederateddomainapp', request.principal.ext_repository = 'ruzickap/my-oci-infra'}"
  ]
}

################################################################################
# Budget - Cost Alert (Budgets are free)
################################################################################

# Everything above is Always Free - any actual cost means something is outside of it
resource "oci_budget_budget" "monthly" {
  compartment_id = local.oci_tenancy_ocid
  display_name   = "monthly-account-budget"
  description    = "Alert on any cost - the tenancy should stay in Always Free"
  amount         = 1
  reset_period   = "MONTHLY"
  target_type    = "COMPARTMENT"
  targets        = [local.oci_tenancy_ocid]
}

resource "oci_budget_alert_rule" "any_cost" {
  budget_id      = oci_budget_budget.monthly.id
  display_name   = "any-actual-cost"
  type           = "ACTUAL"
  threshold      = 0.01
  threshold_type = "ABSOLUTE"
  recipients     = local.my_email
  message        = "OCI tenancy has actual costs - something is outside of Always Free"
}

output "s3_backend_config" {
  description = "OpenTofu \"s3\" backend settings for the OCI Object Storage S3 compatible API"
  value = {
    bucket                      = oci_objectstorage_bucket.opentofu_state.name
    region                      = local.oci_region
    endpoints                   = { s3 = "https://${data.oci_objectstorage_namespace.this.namespace}.compat.objectstorage.${local.oci_region}.oraclecloud.com" }
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
    use_path_style              = true
  }
}

output "s3_access_key_id" {
  description = "Access key ID of the Customer Secret Key (AWS_ACCESS_KEY_ID for the s3 backend)"
  value       = oci_identity_customer_secret_key.opentofu_state.id
}

output "s3_secret_access_key" {
  description = "Secret of the Customer Secret Key (AWS_SECRET_ACCESS_KEY for the s3 backend)"
  value       = oci_identity_customer_secret_key.opentofu_state.key
  sensitive   = true
}

output "github_actions_oidc_config" {
  description = "OCI provider Workload Identity Federation settings for GitHub Actions (OCI_TOKEN_EXCHANGE_* environment variables)"
  value = {
    domain_url    = local.identity_domain_url
    client_id     = oci_identity_domains_app.github_actions.name
    resource_type = oci_identity_domains_identity_propagation_trust.github_actions.impersonating_resource
  }
}

output "github_actions_oidc_client_secret" {
  description = "Client secret of the token exchange OAuth client (OCI_TOKEN_EXCHANGE_CLIENT_SECRET)"
  value       = oci_identity_domains_app.github_actions.client_secret
  sensitive   = true
}
