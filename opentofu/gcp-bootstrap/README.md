# OpenTofu - GCP Bootstrap

OpenTofu Infrastructure as Code project managing the Google Cloud Storage
bucket `ruzickap-gcp-tfstate` for state files of other (current and future)
OpenTofu / Terraform code, in the GCP
[free tier](https://cloud.google.com/free/docs/free-cloud-features#free-tier-usage-limits).

## Overview

This project provisions and manages:

- **Project** - `ruzickap-gcp-tfstate` linked to the billing account, no
  default network
- **Cloud Storage Bucket** - `ruzickap-gcp-tfstate` in `us-east1` (private,
  versioned) for the native `gcs` backend
- **Bucket IAM** - each state consumer can read/write only its own prefix
- **Budget Alert** - e-mail alert on any actual cost of the billing account

```mermaid
flowchart LR
  user(["👤 petr.ruzicka@gmail.com<br/>local encrypted state"])
  gcp(["⚙️ opentofu/gcp<br/>tofu-ci"])
  future(["🧩 Future code"])

  subgraph billing["💳 Billing account"]
    budget["🔔 Budget alert<br/>any cost"]
    subgraph project["🗄️ Project ruzickap-gcp-tfstate"]
      gcs[("🪣 gs://ruzickap-gcp-tfstate<br/>us-east1, versioned")]
    end
  end

  user -- "mise run apply" --> project
  user --> budget
  gcp -- "prefix ruzickap/my-git-projects/opentofu/gcp/" --> gcs
  future -. "own prefix" .-> gcs

  classDef ext fill:#fde68a,stroke:#b45309,color:#000
  classDef sec fill:#fecaca,stroke:#b91c1c,color:#000
  classDef svc fill:#bfdbfe,stroke:#1d4ed8,color:#000
  class user,gcp,future ext
  class budget sec
  class gcs svc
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
Application Default Credentials are not changed. fnox (`fnox.toml`) reads
`TF_VAR_opentofu_encryption_passphrase` from AWS SSM Parameter Store
(`my-aws` profile created by [`opentofu/aws`](../aws/)). There is no CI.

### Outputs

| Name          | Sensitive | Description                                   |
|---------------|-----------|-----------------------------------------------|
| `bucket_name` | No        | Cloud Storage bucket for OpenTofu state files |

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
under its prefix only. The principal must exist before it is added.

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
mise run tofu output
```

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

Rarely needed. Destroy (or migrate) all code using the bucket first, then
delete all objects including old versions:

```bash
gcloud storage ls --all-versions --recursive gs://ruzickap-gcp-tfstate --account petr.ruzicka@gmail.com
gcloud storage rm --all-versions --recursive "gs://ruzickap-gcp-tfstate/**" --account petr.ruzicka@gmail.com
cd opentofu/gcp-bootstrap || exit
mise run destroy
```

`mise run destroy` asks for a confirmation (default "no"), then `tofu destroy`
asks again. It deletes the budget, the bucket and the project. The project
stays "pending deletion" for 30 days and the project ID can not be reused;
the bucket name can be reused after the deletion.
