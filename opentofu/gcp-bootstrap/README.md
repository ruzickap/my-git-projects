# OpenTofu - GCP Bootstrap

OpenTofu Infrastructure as Code project managing the Google Cloud Storage
bucket `ruzickap-gcp-tfstate` for state files of other (current and future)
OpenTofu / Terraform code and the CI identity of
[`tofu-gcp.yml`](../../.github/workflows/tofu-gcp.yml), in the GCP
[free tier](https://cloud.google.com/free/docs/free-cloud-features#free-tier-usage-limits).

## Overview

This project provisions and manages:

- **Project** - `gcp-bootstrap-YYMMDDhhmm` (UTC creation time - deleted
  project IDs can never be reused) linked to the billing account, no default
  network
- **Cloud Storage Bucket** - `ruzickap-gcp-tfstate` in `us-east1` (private,
  versioned) for the native `gcs` backend
- **Bucket IAM** - each state consumer can read/write only its own prefix
- **Workload Identity Federation** - pool `github` + service account
  `tofu-ci` (`roles/billing.user`) for `tofu-gcp.yml`; `opentofu/gcp` gives it
  `roles/owner` in its project. It lives here, so destroying the managed
  projects does not delete the CI identity
- **Budget Alert** - e-mail alert on any actual cost of the billing account

```mermaid
flowchart LR
  user(["👤 petr.ruzicka@gmail.com<br/>local encrypted state"])
  gha(["⚙️ GitHub Actions<br/>tofu-gcp.yml"])
  future(["🧩 Future code"])

  subgraph billing["💳 Billing account"]
    budget["🔔 Budget alert<br/>any cost"]
    subgraph project["🗄️ Project gcp-bootstrap-YYMMDDhhmm"]
      gcs[("🪣 gs://ruzickap-gcp-tfstate<br/>us-east1, versioned")]
      wif["🔑 Workload Identity<br/>pool github"]
      sa["🤖 Service account<br/>tofu-ci"]
    end
    vmproject["☁️ Project gcp-vm-YYMMDDhhmm<br/>(opentofu/gcp)"]
  end

  user -- "mise run apply" --> project
  user --> budget
  gha -- OIDC --> wif --> sa
  sa -- "prefix ruzickap/my-git-projects/opentofu/gcp/" --> gcs
  sa -. "owner" .-> vmproject
  future -. "own prefix" .-> gcs

  classDef ext fill:#fde68a,stroke:#b45309,color:#000
  classDef sec fill:#fecaca,stroke:#b91c1c,color:#000
  classDef svc fill:#bfdbfe,stroke:#1d4ed8,color:#000
  class user,gha,future ext
  class budget,wif,sa sec
  class gcs,vmproject svc
  style billing fill:#f5f3ff,stroke:#7c3aed
  style project fill:#fff7ed,stroke:#ea580c
```

## Architecture

### State

- **Local** `terraform.tfstate` in this directory (ignored by git) - the
  bucket can not store its own state
- **Encryption**: `pbkdf2` key provider + `aes_gcm` method for state and plan
  (both `enforced`), passphrase `TF_VAR_opentofu_encryption_passphrase` - the
  same as [`opentofu/oci`](../oci/)
- Losing the local state does not touch the bucket - import the resources
  again (`tofu import`)

### Authentication

The mise tasks set `GOOGLE_OAUTH_ACCESS_TOKEN` from
`gcloud auth print-access-token --account petr.ruzicka@gmail.com` - the
Application Default Credentials are not changed, and a task fails when
`gcloud` fails (no fallback to them). fnox (`fnox.toml`) reads
`TF_VAR_opentofu_encryption_passphrase` from AWS SSM Parameter Store
(`my-aws` profile created by
[`opentofu/aws-bootstrap`](../aws-bootstrap/)). There is no CI for this
module.

### Outputs

| Name                  | Sensitive | Description                                          |
|-----------------------|-----------|------------------------------------------------------|
| `bucket_name`         | No        | Cloud Storage bucket for OpenTofu state files        |
| `github_actions_auth` | No        | `google-github-actions/auth` settings for `tofu-gcp` |

## Managed Resources

### Cloud Storage Bucket (`ruzickap-gcp-tfstate`)

- `us-east1`, `STANDARD` storage class, uniform bucket-level access, public
  access prevention enforced, Google-managed encryption key
- Versioning enabled, noncurrent versions deleted after 90 days, soft delete
  disabled (versioning already keeps the old state files)
- `force_destroy = false` - deleting the bucket (and the project with it)
  fails while it holds any object, including old versions, so the state of
  other code can not be lost by accident

### State Consumers

`local.state_consumers` maps a state prefix to a principal. The principal gets
`roles/storage.objectUser` with an IAM condition: list the bucket + objects
under its prefix only.

- The principal must exist - apply fails for a missing service account
  (`tofu-ci` is created here, so it always exists)
- A deleted and re-created service account is a new identity - run
  `mise run apply` here again, otherwise its CI gets HTTP 403 on `tofu init`

### Workload Identity Federation

- Only `main` and `pull_request` runs of `ruzickap/my-git-projects` are
  trusted (same as the AWS role)
- APIs of this project (`cloudresourcemanager`, `serviceusage`, `iam`, ...)
  are used for the quota of the `tofu-ci` calls to other projects too

### Budget Alert (`monthly-account-budget`)

- Monthly budget of 1 (currency of the billing account) for the whole
  billing account
- E-mail to the billing account admins on any actual cost

### Never paying - GCP free tier

- Cloud Storage: 5 GB-months, 5,000 Class A and 50,000 Class B operations per
  month - only in `us-east1`, `us-west1` and `us-central1` (region
  precondition on the bucket)
- Old state versions are deleted after 90 days, no soft delete storage
- Budgets are free

## Run OpenTofu

```bash
cd opentofu/gcp-bootstrap || exit
mise run init
mise run plan
mise run apply
mise run tofu output github_actions_auth
```

After the first apply (and every re-create), put the `github_actions_auth`
values into `.github/workflows/tofu-gcp.yml` and the `service_account` into
`tofu_ci_member` in [`opentofu/gcp`](../gcp/main.tf).

## Use the Bucket as a Backend

Add the principal of the new code to `state_consumers`, apply, and use:

```hcl
terraform {
  backend "gcs" {
    bucket = "ruzickap-gcp-tfstate"
    prefix = "<owner>/<repository>/<path>"
  }
}
```

## Delete Everything

Rarely needed. Destroy (or migrate) all code using the bucket or `tofu-ci`
first:

```bash
cd opentofu/gcp-bootstrap || exit
mise run destroy
```

`mise run destroy`:

1. asks for a mise confirmation (default "no")
2. saves a destroy plan - fails (and deletes nothing) when fnox, the local
   state or the Google access does not work
3. lists the state files in the bucket (incl. old versions) and asks you to
   type the bucket name - **the point of no return**
4. deletes the state files and applies the saved destroy plan without asking
   again, so the resources are not left without their state files

It deletes the state files, the budget, the bucket, `tofu-ci` with its
Workload Identity Federation and the project. The
project stays "pending deletion" for 30 days and its ID can never be reused -
the next apply creates a project with a new ID (date suffix); the bucket name
can be reused after the deletion.
