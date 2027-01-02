# OpenTofu

![OpenTofu compatibility](https://img.shields.io/badge/OpenTofu-Compatible-FFDA18?logo=opentofu&logoColor=white)

This directory contains OpenTofu root modules managing personal infrastructure.
Each subdirectory is an independent module with its own state, backend, and
provider configuration.

## Modules

| Directory                                 | Description                                                                                           |
|-------------------------------------------|-------------------------------------------------------------------------------------------------------|
| [`aws-bootstrap`](aws-bootstrap/)         | AWS `aws-cli` user + `~/.aws` files, S3 state bucket, GitHub Actions OIDC, budget, SSM from KeePassXC |
| [`aws`](aws/)                             | AWS DynamoDB/Cognito (container-image-scans)                                                          |
| [`cloudflare-github`](cloudflare-github/) | Cloudflare, GitHub, UptimeRobot (secrets read from AWS SSM)                                           |

The `cloudflare-github` module stores state **encrypted** (AES-GCM with PBKDF2
key) in an AWS S3 bucket (`ruzickap-my-git-projects-opentofu-state-files`).
The `aws` and `oci` modules use the same bucket and passphrase. The
`aws-bootstrap` module uses a **local** state file, **encrypted** with the
SHA-512 hash of the
KeePassXC password.

## Module Dependency Order

The `aws-bootstrap` module **must be applied first** -- it provisions the S3
state bucket and the `aws-cli` IAM user and writes the `my-aws` profile to the
standard `~/.aws/credentials` and `~/.aws/config` files. The other modules
depend on this profile (`AWS_PROFILE` is set in `mise.toml`).

Only the `aws-bootstrap` module (SSM parameters, `[default]` AWS CLI profile)
reads secrets from the KeePassXC database
`~/Documents/secrets/keepass2.kdbx` (key file `~/Documents/secrets/keepass.key`),
group `aws-ssm-parameter-store`. It requires the KeePassXC password, which
its mise `enter` hook asks for:

```bash
read -rs TF_VAR_keepassxc_password && export TF_VAR_keepassxc_password
```

See [`aws-bootstrap/README.md`](aws-bootstrap/README.md) for the bootstrap and
the KeePassXC entries.

```mermaid
flowchart LR
  bootstrap(["🔑 opentofu/aws-bootstrap<br/>local state, KeePassXC"])
  aws["☁️ opentofu/aws<br/>CI: tofu-aws.yml"]
  cf["🌐 opentofu/cloudflare-github<br/>CI: tofu-cloudflare-github.yml"]
  oci["🗄️ opentofu/oci<br/>CI: tofu-oci.yml"]

  bootstrap -- "S3 state bucket, my-aws profile, SSM, OIDC" --> aws
  bootstrap -- "S3 state bucket, my-aws profile, SSM, OIDC" --> cf
  bootstrap -- "S3 state bucket, my-aws profile, SSM, OIDC" --> oci

  classDef ext fill:#fde68a,stroke:#b45309,color:#000
  classDef svc fill:#bfdbfe,stroke:#1d4ed8,color:#000
  class bootstrap ext
  class aws,cf,oci svc
```
