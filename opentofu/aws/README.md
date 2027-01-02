# OpenTofu - AWS

OpenTofu Infrastructure as Code project managing AWS DynamoDB and Cognito
resources for personal infrastructure, applied by GitHub Actions
([`tofu-aws.yml`](../../.github/workflows/tofu-aws.yml)). No KeePassXC is
needed here - the basic account initialization (S3 state bucket, `aws-cli` IAM
user, `my-aws` AWS CLI profile, GitHub Actions OIDC, SSM parameters from
KeePassXC) is in [`opentofu/aws-bootstrap`](../aws-bootstrap/).

## Overview

This project provisions and manages:

- **Container Image Scans** - DynamoDB table `container-image-scans` written
  by the `ruzickap/container-image-scans` GitHub Actions and read by its
  GitHub Pages site through Cognito guest access, kept in the AWS Always Free
  tier with e-mail alerts

State is stored in the S3 bucket managed by
[`opentofu/aws-bootstrap`](../aws-bootstrap/), **encrypted** using OpenTofu
state encryption (the plan files too).

## Architecture

### Backend

- **Type**: S3 (AWS) - bucket `ruzickap-my-git-projects-opentofu-state-files`,
  key `ruzickap-my-git-projects-opentofu-aws.tfstate`, `use_lockfile`,
  `my-aws` profile (`mise.toml`)
- **Encryption**: `pbkdf2` key provider + `aes_gcm` method for state and plan
  (both `enforced`), passphrase `TF_VAR_opentofu_encryption_passphrase` - the
  same as [`opentofu/oci`](../oci/)

## Managed Resources

### Container Image Scans (DynamoDB + Cognito)

Storage for the [`ruzickap/container-image-scans`](https://github.com/ruzickap/container-image-scans)
scan results. GitHub Actions write them, the GitHub Pages site reads them
directly from the browser - there is no backend code:

```mermaid
flowchart LR
  GHA["GitHub Actions (OIDC)"]
  WEB["GitHub Pages (browser)"]
  COGNITO["Cognito identity pool (guest)"]
  DB[("DynamoDB container-image-scans")]

  GHA -- "PutItem / BatchWriteItem" --> DB
  WEB -- "guest credentials" --> COGNITO
  WEB -- "GetItem / Query" --> DB
```

- **DynamoDB table** `container-image-scans` - partition key `pk`, sort key
  `sk` (both strings), TTL attribute `expires_at` (epoch seconds), deletion
  protection enabled
- **Cognito identity pool** `container-image-scans` - guest
  (unauthenticated) access, enhanced flow only. The guest IAM role
  `Cognito-container-image-scans-guest` can only `GetItem`, `BatchGetItem` and
  `Query` the table (no `Scan`). **Everything in the table is public** - the
  identity pool ID is not a secret and anyone can use it, not only the
  GitHub Pages site
- **Writer role** `GitHubOidc-ruzickap-container-image-scans` - read/write
  access to the table for any workflow of `ruzickap/container-image-scans` on
  `main` and in pull requests. `pull_request` runs from forks get neither
  secrets nor an OIDC token, so they can not assume it. `pull_request_target`
  runs from forks get both (with the `ref:refs/heads/main` subject): never run
  fork code in such a job with `id-token: write`

#### Never paying - AWS Always Free tier

| Service                | Always Free                                | How it is kept there                              |
|------------------------|--------------------------------------------|---------------------------------------------------|
| DynamoDB capacity      | 25 RCU + 25 WCU (all tables in the region) | `PROVISIONED` 2 RCU / 25 WCU - over is throttled  |
| DynamoDB storage       | 25 GB                                      | TTL (`expires_at`) deletes old items for free     |
| Data transfer out      | 100 GB/month (all services)                | successful public reads max. ~42 GB/month (2 RCU) |
| Cognito identity pools | no charge                                  | -                                                 |
| CloudWatch alarms      | 10 alarm metrics                           | 2 alarms                                          |
| SNS                    | 1,000 e-mails/month                        | alarm e-mails only                                |
| Budgets                | free without budget actions                | no budget actions                                 |

> [!WARNING]
> The read capacity limits only the **successful** reads (2 RCU x 8 KB/s =
> ~42 GB/month). Throttled requests still get a small error response, and
> their number is not limited - e.g. 1,000 requests/s of abuse is ~1.3 TB/month
> of data transfer out (~$100). The read throttling alarm reports it within
> 15 minutes - then switch off the guest access (see below).

Paid features are intentionally **not** used: on-demand capacity, auto
scaling, global secondary indexes (they use the shared capacity),
point-in-time recovery, KMS customer managed keys (DynamoDB and SNS), streams
and warm throughput. The skipped Checkov / Trivy checks in `main.tf` say why.
`main.tftest.hcl` (`tofu test`) fails when the table leaves the free tier
(billing mode, table class, capacity, point-in-time recovery, indexes).

The free 25 RCU / 25 WCU are shared by **all** tables in `eu-central-1` -
lower `container_image_scans_write_capacity` before adding another table.
A DynamoDB item can have max. 400 KB.

#### Alerts

- **CloudWatch alarm** `container-image-scans-ReadThrottleEvents` - more
  than 100 reads throttled in each of 3 consecutive 5 minute periods, the
  public demand is above the free capacity (e.g. abuse of the guest access).
  One visitor browsing the dashboard throttles only a few reads (retried).
  Writes come only from own CI (throttled writes are free and retried), so
  they have no alarm. E-mails via the SNS
  topic `cloudwatch-alarms` - **confirm the subscription e-mail** from AWS after
  the first apply, otherwise nothing is delivered
- **Budget** `container-image-scans` - e-mail when the DynamoDB, Cognito, SNS,
  CloudWatch or data transfer costs exceed $0.01 in a month (billing data is
  updated a few times a day)

To stop the public reads immediately, use the kill switch in `main.tf`: swap
the comment of the two `allow_unauthenticated_identities` lines of
`aws_cognito_identity_pool.container_image_scans` (`true` -> `false`) and
apply it locally for speed (`mise run apply`), then merge the same change to
`main` - otherwise the next CI apply (e.g. a Renovate bump) turns the guest
access back on. Guest credentials issued before stay valid until they expire
(max. 1 hour).

### Inputs

| Name                             | Sensitive                  | Description                                   |
|----------------------------------|----------------------------|-----------------------------------------------|
| `opentofu_encryption_passphrase` | yes (sensitive, ephemeral) | OpenTofu state and plan encryption passphrase |

Locally [fnox](https://github.com/jdx/fnox) (`fnox.toml`) reads
`TF_VAR_opentofu_encryption_passphrase` from the SSM parameter
`/github/ruzickap/my-git-projects/actions-secrets/TF_VAR_opentofu_encryption_passphrase`
(`my-aws` profile), in CI it is the GitHub secret of the same name.

### Outputs

| Name                                             | Sensitive | Description                                                  |
|--------------------------------------------------|-----------|--------------------------------------------------------------|
| `container_image_scans_cognito_identity_pool_id` | no        | Cognito identity pool ID for the GitHub Pages guest access   |
| `container_image_scans_dynamodb_table_name`      | no        | Name of the container-image-scans DynamoDB table             |
| `container_image_scans_github_oidc_role_arn`     | no        | ARN of the GitHub Actions OIDC IAM role writing to the table |

## Prerequisites

### Tooling

This module uses [mise](https://mise.jdx.dev/) (`mise.toml`) - it pins the
OpenTofu and fnox versions, sets `AWS_PROFILE=my-aws` and
`AWS_REGION=eu-central-1` and wraps `tofu` in `fnox exec` tasks.

### Apply the `opentofu/aws-bootstrap` Module First

The S3 state bucket, the `my-aws` AWS CLI profile, the GitHub Actions OIDC
provider (read by a data source) and the SSM parameter with the encryption
passphrase are created by
[`opentofu/aws-bootstrap`](../aws-bootstrap/).

### Migration from the single `opentofu/aws` module

One-time move of the old local state (it contained the resources of both
modules, encrypted with the KeePassXC password). Do it **before** the
`tofu-aws.yml` plan of the PR runs - with an empty S3 state CI would plan to
create all resources again. Commit the split first (do not push yet) -
`git checkout main.tf` below restores the committed file.

```bash
RESOURCES='^aws_(cloudwatch_metric_alarm|cognito_|dynamodb_|sns_)|^aws_iam_role(_policy)?\.(container_image_scans_guest|github_actions_container_image_scans)|^aws_budgets_budget\.container_image_scans'

# opentofu/aws-bootstrap - same key, copy the state and forget the resources of opentofu/aws
cp ~/git/my-git-projects/opentofu/aws/terraform.tfstate ~/git/my-git-projects/opentofu/aws-bootstrap/
cd ~/git/my-git-projects/opentofu/aws-bootstrap || exit # the mise hook asks for the KeePass password
tofu init
tofu state list | grep -E "${RESOURCES}" | while read -r ADDR; do tofu state rm "${ADDR}" < /dev/null; done
tofu plan # only tag and ~/.aws file header changes
```

In `opentofu/aws`, temporarily (do not commit) add the `old` key provider and
method to the `encryption` block of `main.tf`, **replace** its existing `state`
block with the one below, and add the variable:

```hcl
key_provider "pbkdf2" "old" {
  passphrase               = sha512(var.keepassxc_password)
  encrypted_metadata_alias = "key_provider.pbkdf2.main"
}
method "aes_gcm" "old" {
  keys = key_provider.pbkdf2.old
}
state {
  method   = method.aes_gcm.main
  enforced = true
  fallback {
    method = method.aes_gcm.old
  }
}
```

The `encrypted_metadata_alias` of `old` must be `key_provider.pbkdf2.main` -
the old state stores its key metadata under the name of the old key provider.

```hcl
variable "keepassxc_password" {
  type      = string
  ephemeral = true
  sensitive = true
}
```

In the same shell (`RESOURCES`), move the local state to S3 (written with the
new key) and forget the resources of `opentofu/aws-bootstrap`:

```bash
cd ~/git/my-git-projects/opentofu/aws || exit
read -rs TF_VAR_keepassxc_password && export TF_VAR_keepassxc_password
fnox exec -- tofu init -migrate-state
fnox exec -- tofu state list | grep -vE "^data\.|${RESOURCES}" | while read -r ADDR; do fnox exec -- tofu state rm "${ADDR}" < /dev/null; done
unset TF_VAR_keepassxc_password
git checkout main.tf
mise run plan # no changes
rm terraform.tfstate terraform.tfstate.backup
```

## Run OpenTofu

[`tofu-aws.yml`](../../.github/workflows/tofu-aws.yml) plans on pull
requests, applies on push to `main` (or on PRs labeled `tofu-apply`) and runs a
weekly drift check that opens an issue. Locally:

```bash
mise run init
mise run plan
mise run apply
```
