# AGENTS.md

Repo-specific notes for `ruzickap/my-git-projects`. General linting, commit,
branch, and PR conventions live in the shared `~/.config/opencode/AGENTS.md`
and are not repeated here. This file only captures what an agent would
otherwise get wrong.

## What this repo actually is

This is **not** an application. It is the owner's personal control plane:

- `gh-repo-defaults/` - template files that multi-gitter **copies into ~30
  other repositories**. Editing a file here changes every downstream repo on
  the next multi-gitter run, not just this one.
- `multi-gitter/` - the engine that distributes `gh-repo-defaults/`
  (`config.yaml` + `multi-gitter-run-script.sh`).
- `opentofu/` - three independent OpenTofu root modules managing the owner's
  real AWS / Cloudflare / GitHub / OCI / UptimeRobot infrastructure.
- `cloudformation/gh-action-iam-role-oidc.yaml` - OIDC provider and
  `GitHubOidcFederatedRole` for the separate RUZICKA_SBX01 AWS account,
  deployed manually by `aws-cloudformation-gh-action.yml`. Not the same
  resources as the OpenTofu `aws` module (that one manages the `my-aws`
  account).
- `README.md` is a personal git/`gh` command cheatsheet. It does **not**
  document this repo's architecture - do not treat it as such.

## This repo dogfoods its own defaults

The root config files (`.mega-linter.yml`, `.rumdl.toml`, `.checkov.yml`,
`lychee.toml`, `SECURITY.md`, `.github/workflows/*`) are **copies** of the
files under `gh-repo-defaults/my-defaults/`. They are plain copies, not
symlinks.

- When you change a shared config, update **both** the root copy and the
  `gh-repo-defaults/my-defaults/` copy, or they silently drift.
- This repo is processed by multi-gitter as `ruzickap/my-git-projects` with the
  `all` MegaLinter flavor (see `multi-gitter-run-script.sh`).

## AGENTS.md is special - do not let it get overwritten

- `copy_defaults()` copies defaults with `--exclude AGENTS.md`, so this file is
  **never** overwritten by a normal multi-gitter run.
- The run script only seeds `AGENTS.md` from `gh-repo-defaults/my-defaults/`
  (then runs `opencode run` with a prompt that rewrites it for the repo) when a
  target repo has **no** `AGENTS.md`.
- Therefore `gh-repo-defaults/my-defaults/AGENTS.md` is a generic starter
  template. This root `AGENTS.md` is meant to be repo-specific and to diverge
  from it. Do not "fix" the divergence by resetting this file to the default.

## OpenTofu - how to run modules

Both modules use [mise](https://mise.jdx.dev/) (`mise.toml`), which pins the
`opentofu` version and exports `AWS_PROFILE=my-aws` / `AWS_REGION=eu-central-1`.
`cloudflare-github` uses `fnox` (`fnox.toml`) to inject `TF_VAR_*` secrets from
AWS SSM Parameter Store via `fnox exec` wrapped in mise tasks - run
`mise run init` / `mise run plan` / `mise run apply` (or the generic
`mise run tofu <args>`, e.g. `mise run tofu output`) there (the archived
`mise-env-fnox` plugin is no longer used). Only `aws-bootstrap` reads its
secrets from KeePassXC (see below); with mise active, just run `tofu init`
and `tofu plan` / `tofu apply` inside that module dir.

- `opentofu/aws-bootstrap/` - **local** state, **encrypted** with the SHA-512
  hash of the KeePassXC password (`TF_VAR_keepassxc_password`, exported by the
  mise `enter` hook which prompts for it), no CI. S3 state bucket, monthly
  budget, GitHub OIDC provider + `GitHubOidc-ruzickap-my-git-projects` role,
  `aws-cli` IAM user and the `~/.aws/credentials` / `~/.aws/config` files
  (`[my-aws]` + `[default]` from KeePassXC entries). Reads
  `~/Documents/secrets/keepass2.kdbx` (+ `keepass.key`) via `keepassxc-cli` +
  `yq`: every entry of the group `aws-ssm-parameter-store` becomes an SSM
  parameter. Must be applied
  **first** - every other module depends on the `my-aws` profile and bucket.
  First-ever apply needs a manual bootstrap (temporary admin key) - see
  `opentofu/aws-bootstrap/README.md`.
- `opentofu/aws/` - the `container-image-scans` DynamoDB / Cognito resources.
  Same S3 backend, passphrase and fnox/mise tasks as `oci`, no KeePassXC. CI:
  `tofu-aws.yml`. Must stay in the AWS Always Free tier.
- `opentofu/cloudflare-github/` - **encrypted** S3 remote state (AES-GCM via
  PBKDF2). Requires `TF_VAR_opentofu_encryption_passphrase`; without it `tofu
  init` against existing state will fail.
- `opentofu/oci/` - OCI Object Storage bucket for state files of other code
  (S3 compatible API). Same S3 backend, passphrase and fnox/mise tasks as
  `cloudflare-github`; the OCI API private key (`OCI_PRIVATE_KEY`) comes from
  SSM `/account/oci/ruzickap/api-key/oci_private_key` (one-line PEM with
  literal `\n`, synced from KeePassXC by `opentofu/aws-bootstrap`). CI:
  `tofu-oci.yml`. Must stay in OCI Always Free (home region precondition).
- `opentofu/gcp-bootstrap/` - GCP project `gcp-bootstrap-<YYMMDDhhmm>` + GCS
  bucket `ruzickap-gcp-tfstate` (state of GCP code, one prefix per consumer
  via IAM conditions), the CI service account `tofu-ci` with its Workload
  Identity Federation for `tofu-gcp.yml`, and the GCP budget alert. **Local**
  encrypted state, no CI - apply it before the code using the bucket. mise
  tasks use a gmail `GOOGLE_OAUTH_ACCESS_TOKEN`.
- `opentofu/gcp/` - GCP project `gcp-vm-<YYMMDDhhmm>` with one free tier
  `e2-micro` VM (no external IPv4 - it is charged; SSH over IPv6 with the
  GitHub keys of `ruzickap`, IAP as backup) and
  `roles/owner` for `tofu-ci` of `gcp-bootstrap`. State in the GCS bucket
  of `opentofu/gcp-bootstrap` (no AWS in CI); fnox/mise tasks as `oci`, plus
  a gmail `GOOGLE_OAUTH_ACCESS_TOKEN`. The first apply must run locally
  (service accounts can not create projects without an organization). Must
  stay in the GCP free tier.
- Provider versions are **pinned exactly** in `main.tf` (e.g. `aws = 6.48.0`);
  Renovate bumps them. Keep `required_providers` blocks sorted (`keep-sorted`).
- `tofu-aws-tests.yml` runs `tofu test` with mocked providers in
  `opentofu/aws/` (DynamoDB stays in the AWS free tier) and
  `opentofu/aws-bootstrap/` (KeePassXC -> SSM guards). That is the only CI of
  `aws-bootstrap` - never plan or apply it in CI (local state + KeePassXC).
  `cloudflare-github` has no automated tests (it touches live infra).

## Gotchas worth knowing

- `local_sensitive_file` in `opentofu/aws-bootstrap/` **fully owns**
  `~/.aws/credentials` and `~/.aws/config`. A `tofu apply` overwrites any
  manual edits to those files. The `[default]` profile points at a *different*
  AWS account whose creds come from KeePassXC entries and are not
  module-managed.
- The local `terraform_validate` pre-commit hook runs `terraform` by default,
  which can not read the encrypted `opentofu/aws-bootstrap` state - set
  `PCT_TFPATH=tofu` (as in CI).
- CI applies `opentofu/aws` (`tofu-aws.yml`), `opentofu/cloudflare-github`
  (`tofu-cloudflare-github.yml`), `opentofu/oci` (`tofu-oci.yml`) and
  `opentofu/gcp` (`tofu-gcp.yml`)
  automatically on push to `main` and on PRs
  labeled `tofu-apply`; the weekly schedule runs a drift check that opens an
  issue. Changing files there is a live infrastructure change.
- On push to `main`, `tf-via-pr` applies the plan saved on the merged PR - a
  direct push (no PR) has no plan and fails. Renovate therefore merges
  provider bumps there as one grouped PR per module (`packageRules` in
  `.github/renovate-global.json5`). The merge-time apply also fails with
  `Saved plan is stale` when another apply ran after the plan (e.g. a PR
  labeled `tofu-apply`); a manual run with `action: apply` runs a fresh
  `tofu apply -auto-approve` of `main` (no saved plan) - use it to recover.
- Only one `tofu-cloudflare-github` plan should run at a time: parallel plans
  hit UptimeRobot's API rate limit (HTTP 429). The workflow plans on label
  events only for the `tofu-apply` / `tofu-plan` labels.
- The CI AWS role (`GitHubOidc-ruzickap-my-git-projects`, AdministratorAccess)
  trusts only the `ref:refs/heads/main` and `pull_request` OIDC subjects. Give
  `id-token: write` only to jobs that assume it.
- `checkov:skip` / `trivy:ignore` inline comments in the `.tf` files are
  intentional (personal-account tradeoffs). Don't remove them to "fix" a scan.
- The `prettier` pre-commit hook **excludes `*.md`**; Markdown is formatted by
  `rumdl` instead. `CHANGELOG.md` is excluded from every linter and is
  generated by release-please - never hand-edit it.
- Branch protection blocks direct commits to `main`/`master`
  (`no-commit-to-branch`). Work on a `chore/`, `feat/`, or `fix/` branch.
