# OpenTofu - OCI

OpenTofu Infrastructure as Code project managing an Oracle Cloud
Infrastructure (OCI) Object Storage bucket for state files of other Terraform
code (via the native Terraform `oci` backend).

## Overview

This project provisions and manages:

- **Object Storage Bucket** - `ruzickap-my-oci-infra-state-files`
  (private, versioned) for Terraform remote state storage (`oci` backend)
- **Lifecycle Policy** - previous object versions deleted after 90 days,
  incomplete multipart uploads aborted after 7 days
- **IAM Policy** - allows the Object Storage service to run the lifecycle
  rules
- **Budget Alert** - e-mail alert on any actual cost

State is stored in the AWS S3 bucket managed by
[`opentofu/aws-bootstrap`](../aws-bootstrap/),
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
[`opentofu/aws-bootstrap`](../aws-bootstrap/):

| Environment variable                    | SSM parameter                                                                            |
|-----------------------------------------|------------------------------------------------------------------------------------------|
| `OCI_PRIVATE_KEY`                       | `/account/oci/ruzickap/api-key/oci_private_key`                                          |
| `TF_VAR_opentofu_encryption_passphrase` | `/github/ruzickap/my-git-projects/actions-secrets/TF_VAR_opentofu_encryption_passphrase` |

`/account/oci/ruzickap/api-key/oci_private_key` is created by `opentofu/aws-bootstrap`
from the KeePassXC entry `aws-ssm-parameter-store/oci_private_key`. The PEM
is stored in **one line** with line breaks as literal `\n` - the `oci`
provider converts them back to line breaks.

### Outputs

| Name                       | Sensitive | Description                                     |
|----------------------------|-----------|-------------------------------------------------|
| `terraform_backend_config` | No        | Terraform `oci` backend settings for the bucket |

## Managed Resources

### Object Storage Bucket (`ruzickap-my-oci-infra-state-files`)

- Terraform state files of other code - the native Terraform
  [`oci` backend](https://developer.hashicorp.com/terraform/language/backend/oci)
  (Terraform >= 1.12, OCI auth incl. Resource Principal, lock file, no static
  keys). OpenTofu has no OCI backend - it would need the S3 compatible API
  with a static Customer Secret Key, so there is none.
- `NoPublicAccess`, Oracle-managed encryption key
- Versioning enabled, `Standard` storage tier, auto tiering disabled
- No `prevent_destroy` - `tofu destroy` deletes it, but OCI refuses to delete
  a bucket with objects: delete all objects **and their old versions** first
  (the state files of the projects using it are lost)
- Created in the tenancy root compartment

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
- IAM policies and Budgets are free

## Prerequisites

### Apply the `opentofu/aws-bootstrap` Module First

The `my-aws` AWS CLI profile and the SSM parameter with the OCI private key
are created by [`opentofu/aws-bootstrap`](../aws-bootstrap/).

### Create the OCI API Key

1. Create an [API signing key](https://docs.oracle.com/en-us/iaas/Content/API/Concepts/apisigningkey.htm)
   in the OCI Console (Profile - API keys - Add API key), download the
   private key and update the values in `main.tf` (`locals`) from the shown
   configuration file preview.

2. Store the private key in KeePassXC as one line (close or lock the
   KeePassXC application first):

   ```bash
   PEM="${HOME}/Downloads/<private-key>.pem"
   printf "KeePass password: " && read -rs KEEPASS_PASSWORD && echo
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

3. Apply `opentofu/aws-bootstrap` to push the entry to SSM Parameter Store.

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

## Use the Bucket as a Terraform Backend

Terraform (>= 1.12) has a native `oci` backend - no static keys. Use the
values from `mise run tofu output terraform_backend_config`:

```hcl
terraform {
  backend "oci" {
    bucket    = "ruzickap-my-oci-infra-state-files"
    namespace = "<namespace>"
    key       = "my-project.tfstate"
    region    = "eu-frankfurt-1"
  }
}
```

API key auth (default `auth = "ApiKey"`): `tenancy_ocid`, `user_ocid`,
`fingerprint` in the backend block and the private key in the
`OCI_private_key` environment variable (the backend reads `OCI_<attribute>`
case-sensitively; literal `\n` are converted to line breaks).
