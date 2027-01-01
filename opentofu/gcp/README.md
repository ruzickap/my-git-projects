# OpenTofu - GCP

OpenTofu Infrastructure as Code project managing one Google Cloud (GCP)
virtual machine in the [free tier](https://cloud.google.com/free/docs/free-cloud-features#compute)
with no payments.

## Overview

This project provisions and manages:

- **Project** - `gcp-vm-YYMMDDhhmm` (UTC creation time - deleted project IDs
  can never be reused) linked to the billing account, no default network
- **Network** - custom VPC, dual-stack subnet (external IPv6) in `us-east1`,
  firewall rules allowing SSH from any IPv6 and from
  [IAP](https://cloud.google.com/iap/docs/using-tcp-forwarding)
- **VM** - `vm01`, `e2-micro`, Debian 13, 30 GB `pd-standard` boot disk,
  external IPv6 only (no external IPv4), user `ruzickap` with the public SSH
  keys from <https://github.com/ruzickap.keys>, Shielded VM,
  [SSHGuard](https://www.sshguard.net/) blocking SSH brute-force sources
  (installed by the startup script, IAP range whitelisted)
- **CI access** - `roles/owner` for the service account `tofu-ci` of
  [`tofu-gcp.yml`](../../.github/workflows/tofu-gcp.yml)

State is stored in the Cloud Storage bucket `ruzickap-gcp-tfstate` managed by
[`opentofu/gcp-bootstrap`](../gcp-bootstrap/) (it also has `tofu-ci`, its
Workload Identity Federation and the budget alert),
**encrypted** using OpenTofu state encryption (the plan files too).

```mermaid
flowchart TB
  user(["👤 petr.ruzicka@gmail.com"])
  gha(["⚙️ GitHub Actions<br/>tofu-gcp.yml"])
  internet(["🌐 IPv6 Internet"])

  subgraph billing["💳 Billing account"]
    subgraph tfstate["🗄️ Project gcp-bootstrap-YYMMDDhhmm"]
      gcs[("🪣 gs://ruzickap-gcp-tfstate<br/>encrypted state")]
      wif["🔑 Workload Identity<br/>pool github"]
      sa["🤖 Service account<br/>tofu-ci"]
    end
    subgraph project["☁️ Project gcp-vm-YYMMDDhhmm"]
      iap["🛡️ IAP TCP forwarding<br/>35.235.240.0/20"]
      subgraph vpc["🕸️ VPC - subnet us-east1 (IPv4 + IPv6)"]
        vm["🖥️ vm01<br/>e2-micro, Debian 13<br/>30 GB pd-standard"]
      end
      apis["🧩 Google APIs<br/>Private Google Access"]
    end
  end

  gha -- OIDC --> wif --> sa
  sa -. "owner, manages" .-> vpc
  sa -- "state (own prefix)" --> gcs
  user -- "ssh ruzickap@IPv6<br/>(GitHub keys)" --> vm
  user -. "backup: ssh via<br/>start-iap-tunnel" .-> iap -- "SSH :22" --> vm
  vm <-- "external IPv6<br/>(no IPv4)" --> internet
  vm --> apis

  classDef ext fill:#fde68a,stroke:#b45309,color:#000
  classDef sec fill:#fecaca,stroke:#b91c1c,color:#000
  classDef compute fill:#bbf7d0,stroke:#15803d,color:#000
  classDef svc fill:#bfdbfe,stroke:#1d4ed8,color:#000
  class user,gha,internet ext
  class wif,sa,iap sec
  class vm compute
  class apis,gcs svc
  style billing fill:#f5f3ff,stroke:#7c3aed
  style tfstate fill:#fff7ed,stroke:#ea580c
  style project fill:#eff6ff,stroke:#2563eb
  style vpc fill:#f0fdf4,stroke:#16a34a
```

## Architecture

### Backend

- **Type**: GCS - bucket `ruzickap-gcp-tfstate`, prefix
  `ruzickap/my-git-projects/opentofu/gcp` (native locking). `tofu-ci` can
  access only this prefix (IAM condition in `opentofu/gcp-bootstrap`)
- **Encryption**: `pbkdf2` key provider + `aes_gcm` method for state and plan
  (both `enforced`), passphrase `TF_VAR_opentofu_encryption_passphrase` - the
  same as [`opentofu/oci`](../oci/)

### CI

[`tofu-gcp.yml`](../../.github/workflows/tofu-gcp.yml) plans on pull
requests, applies on push to `main` (the plan saved on the merged PR) or on
PRs labeled `tofu-apply`, and runs a weekly drift check that opens the issue
`OpenTofu GCP drift detected`. It authenticates to GCP with Workload Identity
Federation as `tofu-ci` (managed by `opentofu/gcp-bootstrap`) - only `main`
and `pull_request` runs of `ruzickap/my-git-projects` are trusted (same as the
AWS role). A manual run with `action: apply` runs a fresh
`tofu apply -auto-approve` of `main`. There is no `destroy` action - destroy
locally (see below). CI needs no
AWS access, the passphrase comes from the `TF_VAR_OPENTOFU_ENCRYPTION_PASSPHRASE`
secret.

### Authentication

- **Locally**: the mise tasks set `GOOGLE_OAUTH_ACCESS_TOKEN` from
  `gcloud auth print-access-token --account petr.ruzicka@gmail.com` - the
  Application Default Credentials are not changed and a failing `gcloud`
  stops the task (no fallback to them). fnox reads the passphrase
  from AWS SSM Parameter Store (`my-aws` profile).
- **CI**: Workload Identity Federation, no static keys

### Outputs

| Name              | Sensitive | Description                              |
|-------------------|-----------|------------------------------------------|
| `ssh_command`     | No        | SSH to the VM over IPv6                  |
| `ssh_command_iap` | No        | SSH to the VM through IAP (without IPv6) |

## Never paying - GCP free tier

| Cost trap                                                        | Avoided by                                                      |
|------------------------------------------------------------------|-----------------------------------------------------------------|
| External IPv4 on a VM - $0.005/h (~$3.6/month), 1 h/month free   | No external IPv4 - external IPv6 is free                        |
| VM outside `us-west1`, `us-central1`, `us-east1` or not e2-micro | `e2-micro` in `us-east1` + region precondition                  |
| Default `pd-balanced` disk                                       | `pd-standard`, 30 GB (the free limit)                           |
| Cloud NAT, VPC Flow Logs, snapshots                              | Not used                                                        |
| Egress over 1 GB/month                                           | Not preventable - the budget alert (`gcp-bootstrap`) catches it |

The free e2-micro is limited by hours per month, not by instances - a second
VM in the billing account is charged. Without IPv4 the VM can reach only IPv6
hosts and Google APIs (Private Google Access); IPv4-only hosts like
`github.com` are unreachable.

## First Apply (Bootstrap)

Service accounts can not create projects without an organization, so the
first apply runs locally as the user, after
[`opentofu/gcp-bootstrap`](../gcp-bootstrap/) (state bucket and `tofu-ci`):

```bash
# 1. State bucket + tofu-ci, then put the project number into tofu-gcp.yml
cd opentofu/gcp-bootstrap || exit
mise run init
mise run apply
mise run tofu output github_actions_auth

# 2. This module
cd ../gcp || exit
mise run init
mise run apply
```

CI works from then on.

## Run OpenTofu

```bash
cd opentofu/gcp || exit
mise run init
mise run plan
mise run apply
mise run tofu output
```

## Connect to the VM

The user `ruzickap` gets the public SSH keys from
<https://github.com/ruzickap.keys> (OS Login is disabled, it ignores them). A
key change on GitHub is applied by the next `tofu apply` (in place). Port 22
is open to any IPv6 - key authentication only.

```bash
cd opentofu/gcp || exit
# Over IPv6 - the client needs a working IPv6 connection
eval "$(mise run tofu output -raw ssh_command)"
# Backup without IPv6 - own SSH key through IAP TCP forwarding
eval "$(mise run tofu output -raw ssh_command_iap)"
```

Do not use `gcloud compute ssh` - it adds its own keys to the VM metadata,
which the next apply removes.

The startup script (SSHGuard) runs only at boot. After changing it, apply
and run it on the VM:

```bash
cd opentofu/gcp || exit
eval "$(mise run tofu output -raw ssh_command_iap) sudo google_metadata_script_runner startup"
```

## Delete Everything

Run locally as the project creator (`deletion_policy = "DELETE"` is set on
the project):

```bash
cd opentofu/gcp || exit
mise run destroy
```

It asks for a confirmation first (default "no"). It deletes the project
with everything in it. The state stays in `gs://ruzickap-gcp-tfstate` (empty),
`tofu-ci` and the budget in `gcp-bootstrap`. The project stays "pending
deletion" for 30 days; the next apply creates a project with a new ID (date
suffix). To retire the module permanently, remove
`opentofu/gcp`, `tofu-gcp.yml` and its `state_consumers` entry in
`gcp-bootstrap` in a PR after the destroy - otherwise the weekly drift check
fails.
