# OpenTofu - OCI

OpenTofu Infrastructure as Code project managing an Oracle Cloud
Infrastructure (OCI) Object Storage bucket for OpenTofu state files of other
OpenTofu code (via the OCI S3 compatible API).

## Overview

This project provisions and manages:

- **Object Storage Bucket** - `ruzickap-my-git-projects-opentofu-state-files`
  (private, versioned) for OpenTofu remote state storage
- **Lifecycle Policy** - previous object versions deleted after 90 days,
  incomplete multipart uploads aborted after 7 days
- **IAM Policy** - allows the Object Storage service to run the lifecycle
  rules
- **Customer Secret Key** - S3 compatible access key for the OpenTofu `s3`
  backend
- **GitHub Actions OIDC** - token exchange OAuth client, Identity
  Propagation Trust and IAM policies for GitHub Actions without OCI API keys
  (Workload Identity Federation)
- **Budget Alert** - e-mail alert on any actual cost

State is stored in the AWS S3 bucket managed by [`opentofu/aws`](../aws/),
**encrypted** using OpenTofu state encryption (the plan files too).

## Architecture

### Backend

- **Type**: S3 (AWS) - bucket `ruzickap-my-git-projects-opentofu-state-files`,
  key `ruzickap-my-git-projects-opentofu-oci.tfstate`, `use_lockfile`
- **Encryption**: `pbkdf2` key provider + `aes_gcm` method for state and plan
  (both `enforced`), passphrase `TF_VAR_opentofu_encryption_passphrase` - the
  same as [`opentofu/cloudflare-github`](../cloudflare-github/)

### CI

[`tofu-oci.yml`](../../.github/workflows/tofu-oci.yml) plans on pull
requests, applies on push to `main` (the plan saved on the merged PR) or on
PRs labeled `tofu-apply`, and runs a weekly drift check that opens the issue
`OpenTofu OCI drift detected`. It reads `OCI_PRIVATE_KEY` from SSM Parameter
Store with the `MY_AWS_AWS_ROLE_TO_ASSUME` OIDC role. A manual run with
`action: apply` runs a fresh `tofu apply -auto-approve` of `main` - use it
after a `Saved plan is stale` failure. A manual run with `action: destroy`
runs `tofu apply -destroy -auto-approve` - it deletes all resources of this
module without a confirmation. To retire the module permanently, remove
`opentofu/oci` and `tofu-oci.yml` in a PR after the destroy - otherwise the
weekly drift check reports the missing resources.

### Authentication

The `oci` provider uses API key authentication:

- `tenancy_ocid`, `user_ocid`, `fingerprint` and `region` (not secrets) are
  set in `main.tf` (`locals`)
- the private key is read by the provider from the `OCI_PRIVATE_KEY`
  environment variable

### Secrets Management

[fnox](https://github.com/jdx/fnox) (`fnox.toml`) reads the secrets from AWS
SSM Parameter Store (`eu-central-1`) using the `my-aws` profile created by
[`opentofu/aws`](../aws/):

| Environment variable                    | SSM parameter                                                                            |
|-----------------------------------------|------------------------------------------------------------------------------------------|
| `OCI_PRIVATE_KEY`                       | `/account/oci/ruzickap/api-key/oci_private_key`                                          |
| `TF_VAR_opentofu_encryption_passphrase` | `/github/ruzickap/my-git-projects/actions-secrets/TF_VAR_opentofu_encryption_passphrase` |

`/account/oci/ruzickap/api-key/oci_private_key` is created by `opentofu/aws`
from the KeePassXC entry `aws-ssm-parameter-store/oci_private_key`. The PEM
is stored in **one line** with line breaks as literal `\n` - the `oci`
provider converts them back to line breaks.

### Outputs

| Name                                | Sensitive | Description                                      |
|-------------------------------------|-----------|--------------------------------------------------|
| `s3_backend_config`                 | No        | OpenTofu `s3` backend settings for the bucket    |
| `s3_access_key_id`                  | No        | Customer Secret Key ID (`AWS_ACCESS_KEY_ID`)     |
| `s3_secret_access_key`              | Yes       | Customer Secret Key (`AWS_SECRET_ACCESS_KEY`)    |
| `github_actions_oidc_config`        | No        | Token exchange settings (`OCI_TOKEN_EXCHANGE_*`) |
| `github_actions_oidc_client_secret` | Yes       | Token exchange OAuth client secret               |

## Managed Resources

### Object Storage Bucket (`ruzickap-my-git-projects-opentofu-state-files`)

- `NoPublicAccess`, Oracle-managed encryption key
- Versioning enabled, `Standard` storage tier, auto tiering disabled
- No `prevent_destroy` - `tofu destroy` deletes it, but OCI refuses to delete
  a bucket with objects: delete all objects **and their old versions** first
  (the state files of the projects using it are lost)
- Created in the tenancy root compartment

### Customer Secret Key (`opentofu-state-s3-backend`)

- S3 compatible credentials of the OCI user (max. 2 keys per user)
- The secret is returned only on create and kept in the encrypted state

### GitHub Actions OIDC (`github-actions`)

GitHub Actions workflows exchange their OIDC token for a short-lived OCI
Resource Principal Session Token (RPST) - the `oci` provider does it with
`auth = "WorkloadIdentityFederation"` (`OCI_AUTH` and `OCI_TOKEN_EXCHANGE_*`
environment variables):

- **OAuth client** `github-actions-token-exchange` in the `Default` identity
  domain - only calls the token exchange, no admin roles
- **Identity Propagation Trust** `github-actions` - issuer
  `https://token.actions.githubusercontent.com` (one trust per issuer in a
  domain, shared by all repositories), only for `repository_owner`
  `ruzickap` and audience `https://cloud.oracle.com`, resource type
  `github_actions`, propagates the `repository` claim
- **IAM policy** per repository - `request.principal.type =
  'identityfederateddomainapp'` and `request.principal.ext_repository`:
  - `github-actions-ruzickap-my-oci-infra` - OKE in
    [`ruzickap/my-oci-infra`](https://github.com/ruzickap/my-oci-infra)
    (`inspect all-resources`, `manage` cluster, instance, virtual network and
    volume families - no IAM)

### Budget Alert (`monthly-account-budget`)

- Monthly budget of 1 (currency of the account) for the whole tenancy
- E-mail to `petr.ruzicka@gmail.com` on any actual cost (> 0.01)

### Never paying - OCI Always Free tier

Everything stays in the OCI [Always Free](https://docs.oracle.com/en-us/iaas/Content/FreeTier/freetier_topic-Always_Free_Resources.htm)
tier:

- Object Storage is free up to 20 GB and 50,000 API requests per month in
  the **home region** only - a precondition fails the plan if `oci_region`
  is not the home region of the tenancy
- Old object versions are deleted after 90 days to keep the storage low
- IAM policies, Customer Secret Keys, Budgets and the apps and trusts of
  the `Default` (free) identity domain are free

## Prerequisites

### Apply the `opentofu/aws` Module First

The `my-aws` AWS CLI profile and the SSM parameter with the OCI private key
are created by [`opentofu/aws`](../aws/).

### Create the OCI API Key

1. Create an [API signing key](https://docs.oracle.com/en-us/iaas/Content/API/Concepts/apisigningkey.htm)
   in the OCI Console (Profile - API keys - Add API key), download the
   private key and update the values in `main.tf` (`locals`) from the shown
   configuration file preview.

2. Store the private key in KeePassXC as one line (close or lock the
   KeePassXC application first):

   ```bash
   PEM="${HOME}/Downloads/<private-key>.pem"
   read -rsp "KeePass password: " KEEPASS_PASSWORD && echo
   {
     printf '%s\n' "${KEEPASS_PASSWORD}"
     awk '{printf "%s\\n", $0}' "${PEM}"
     echo
   } | keepassxc-cli add --quiet --password-prompt \
     --key-file ~/Documents/secrets/keepass.key \
     --username "/account/oci/ruzickap/api-key/oci_private_key" \
     --url "https://cloud.oracle.com" \
     --notes "OCI API signing key (PEM private key) for tenancy ruzickap" \
     ~/Documents/secrets/keepass2.kdbx "aws-ssm-parameter-store/oci_private_key"
   unset KEEPASS_PASSWORD
   ```

3. Apply `opentofu/aws` to push the entry to SSM Parameter Store.

## Run OpenTofu

With mise, the `init` / `plan` / `apply` tasks in `mise.toml` wrap `tofu` in
`fnox exec`. The generic `tofu` task does the same for any other command:

```bash
cd opentofu/oci || exit
mise run init
mise run plan
mise run apply
mise run destroy
mise run tofu output
```

Without mise:

```bash
export AWS_PROFILE=my-aws
fnox exec -- tofu init
fnox exec -- tofu apply
fnox exec -- tofu destroy
```

## Use the Bucket as a Backend

OpenTofu has no native OCI backend - use the `s3` backend with the values
from `mise run tofu output s3_backend_config`:

```hcl
terraform {
  backend "s3" {
    bucket                      = "ruzickap-my-git-projects-opentofu-state-files"
    key                         = "my-project.tfstate"
    region                      = "eu-frankfurt-1"
    endpoints                   = { s3 = "https://<namespace>.compat.objectstorage.eu-frankfurt-1.oraclecloud.com" }
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
    use_path_style              = true
  }
}
```

Pass the credentials only to the backend - exported `AWS_ACCESS_KEY_ID` /
`AWS_SECRET_ACCESS_KEY` would also be used by the AWS provider and AWS CLI:

```bash
OCI_DIR="${HOME}/git/my-git-projects/opentofu/oci"
tofu init \
  -backend-config="access_key=$(mise -C "${OCI_DIR}" run tofu output -raw s3_access_key_id)" \
  -backend-config="secret_key=$(mise -C "${OCI_DIR}" run tofu output -raw s3_secret_access_key)"
```

`tofu init` saves the backend credentials in the git ignored
`.terraform/terraform.tfstate` of that project.
