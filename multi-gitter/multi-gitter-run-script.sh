#!/usr/bin/env bash

set -euo pipefail

# Configuration
GH_REPO_DEFAULTS_BASE="${GH_REPO_DEFAULTS_BASE:-${HOME}/git/my-git-projects/gh-repo-defaults}"
SED="$(command -v gsed || command -v sed)"

# Simple logging
log() { echo "[$(date +'%H:%M:%S')] ${*}" >&2; }
log_info() { log "❇️ INFO: ${*}"; }
log_error() { log "❌ ERROR: ${*}"; }
die() {
  log_error "${*}"
  exit 1
}

# Validation
[[ -n "${REPOSITORY:-}" ]] || die "REPOSITORY environment variable required"
[[ -d "${GH_REPO_DEFAULTS_BASE}" ]] || die "Defaults directory not found: ${GH_REPO_DEFAULTS_BASE}"
command -v gh > /dev/null || die "gh not found"
command -v rclone > /dev/null || die "rclone not found"
command -v git > /dev/null || die "git not found"

# Core functions
copy_defaults() {
  local SOURCE_DIR="${1}"

  if [[ ! -d "${SOURCE_DIR}" ]]; then
    log_error "Source directory not found: ${SOURCE_DIR}"
    return 1
  fi

  log_info "${SOURCE_DIR##*/} | ${REPOSITORY}"
  if ! rclone copyto --verbose --stats 0 --no-update-modtime --no-update-dir-modtime --exclude AGENTS.md "${SOURCE_DIR}" .; then
    log_error "Failed to copy from: ${SOURCE_DIR}"
    return 1
  fi
}

checkout_files() {
  for FILE in "${@}"; do
    if git checkout "${FILE}" 2> /dev/null; then
      log_info "Checked out: ${FILE}"
    else
      log_error "Skipped: ${FILE}"
    fi
  done
}

remove_files() {
  for FILE in "${@}"; do
    [[ -f "${FILE}" ]] && rm "${FILE}" && log_info "Removed: ${FILE}"
  done
}

private_repository() {
  if [[ "$(gh repo view "${REPOSITORY}" --json isPrivate --jq '.isPrivate' 2> /dev/null)" == "true" ]]; then
    log_info "Private repository detected: ${REPOSITORY}"
    remove_files ".github/workflows/codeql.yml" ".github/workflows/scorecards.yml"
    # Only the copied default - the repository's own scheduled workflows must keep their schedule
    # shortcut: stale.yml is the only remaining default with a schedule, list new scheduled defaults here
    "${SED}" -i -E '/^[[:space:]]*schedule:[[:space:]]*$/ { N; /^[[:space:]]*schedule:[[:space:]]*\n[[:space:]]*-[[:space:]]*cron:[[:space:]]*.*$/d; }' .github/workflows/stale.yml
  fi
}

megalinter_flavor() {
  local FLAVOR="${1}"
  local MEGALINTER_FILE=".github/workflows/mega-linter.yml"
  local REPLACEMENT="oxsecurity/megalinter/flavors/${FLAVOR}"

  if [[ ! -f "${MEGALINTER_FILE}" ]]; then
    log_error "MegaLinter workflow not found: ${MEGALINTER_FILE} !"
    return 1
  fi

  [[ "${FLAVOR}" == "all" ]] && REPLACEMENT="oxsecurity/megalinter"

  "${SED}" -i "s@uses: oxsecurity/megalinter/flavors/documentation@uses: ${REPLACEMENT}@" "${MEGALINTER_FILE}"
  log_info "Set MegaLinter flavor to: ${FLAVOR}"
}

# Main processing
log_info "👉 Processing ${REPOSITORY}"

# Always copy base defaults
copy_defaults "${GH_REPO_DEFAULTS_BASE}/my-defaults"
"${SED}" -i "s@/ruzickap/my-git-projects/@/${REPOSITORY}/@" ".github/ISSUE_TEMPLATE/config.yml"

# Remove code not applicable to private repositories
private_repository

# Upgrade all in GH Actions
# gh-aw actions live in generated *.lock.yml files - bumping them without `gh aw compile` breaks the workflow
actions-up --yes --min-age 3 --exclude 'github/gh-aw-actions'

# Repository-specific handling
case "${REPOSITORY}" in
  ruzickap/action-my-markdown-link-checker | ruzickap/action-my-markdown-linter)
    copy_defaults "${GH_REPO_DEFAULTS_BASE}/action"
    megalinter_flavor all
    ;;
  ruzickap/action-*)
    copy_defaults "${GH_REPO_DEFAULTS_BASE}/action"
    ;;
  ruzickap/alba-znamek)
    # Own .mega-linter.yml: excludes the photos and the generated stamp data from linting
    checkout_files ".mega-linter.yml"
    megalinter_flavor all
    ;;
  ruzickap/andytrip.xvx.cz)
    # Own .mega-linter.yml: skips vendored .agents/ and generated files, EmDash template style
    checkout_files ".mega-linter.yml"
    # EmDash (Astro/TypeScript) - JS/TS linters are not in the documentation flavor
    megalinter_flavor all
    ;;
  ruzickap/ansible-raspberry-pi-os)
    copy_defaults "${GH_REPO_DEFAULTS_BASE}/ansible"
    megalinter_flavor all
    ;;
  ruzickap/ansible-my_workstation)
    copy_defaults "${GH_REPO_DEFAULTS_BASE}/ansible"
    checkout_files ".gitignore"
    megalinter_flavor all
    ;;
  ruzickap/ansible-*)
    copy_defaults "${GH_REPO_DEFAULTS_BASE}/ansible"
    ;;
  ruzickap/brewwatch)
    checkout_files ".mega-linter.yml"
    megalinter_flavor all
    ;;
  ruzickap/claude-courses)
    megalinter_flavor python
    ;;
  ruzickap/container-image-scans)
    # Own .mega-linter.yml: Python linters read their settings from pyproject.toml
    checkout_files ".mega-linter.yml"
    megalinter_flavor all
    ;;
  ruzickap/cv)
    # Own release-please.yml: builds the LaTeX PDF for the release
    # Default documentation flavor - "all" does not fit on the private repo runner disk (LATEX_CHKTEX disabled)
    checkout_files ".github/workflows/release-please.yml" ".mega-linter.yml"
    ;;
  ruzickap/gha-test)
    remove_files ".github/workflows/pr-slack-notification.yml"
    ;;
  ruzickap/k8s-multicluster-gitops)
    megalinter_flavor cupcake
    ;;
  ruzickap/malware-cryptominer-container)
    checkout_files ".github/workflows/release-please.yml"
    megalinter_flavor cupcake
    ;;
  ruzickap/megalinter-custom-flavor-my-repos)
    # Lint with the image this repo builds (action.yml), also on the Renovate branches that bump it
    "${SED}" -i -e 's|uses: oxsecurity/megalinter/flavors/documentation@.*|uses: ./|' \
      -e "s|!startsWith(github.ref_name, 'chore/renovate/') && ||" .github/workflows/mega-linter.yml
    ;;
  ruzickap/my-git-projects)
    megalinter_flavor all
    ;;
  ruzickap/my-oci-infra)
    # Terraform linters (tflint, terraform fmt) are not in the documentation flavor
    megalinter_flavor all
    ;;
  ruzickap/my-stocks)
    checkout_files ".mega-linter.yml"
    # Full "all" image does not fit on the private repo runner disk
    megalinter_flavor cupcake
    ;;
  ruzickap/petr.ruzicka.dev | ruzickap/xvx.cz)
    copy_defaults "${GH_REPO_DEFAULTS_BASE}/hugo"
    ;;
  ruzickap/pre-commit-wizcli)
    # Own release-please.yml: reads release-please-config.json (bumps README.md versions)
    checkout_files ".github/workflows/release-please.yml"
    megalinter_flavor cupcake
    ;;
  ruzickap/ruzickap.github.io)
    checkout_files ".rumdl.toml" ".mega-linter.yml"
    megalinter_flavor ruby
    ;;
  ruzickap/wiz-certification-notes)
    checkout_files ".rumdl.toml"
    ;;
  *)
    log_info "Using default configuration for ${REPOSITORY}"
    ;;
esac

# Apply rumdl fixes so new rules (e.g. MD060) don't break downstream linting
if [[ -f ".rumdl.toml" ]]; then
  log_info "Formatting Markdown files with rumdl"
  rumdl fmt . || true
fi

# Seed a missing AGENTS.md from the defaults and let opencode make it repo-specific
if [[ ! -f "AGENTS.md" ]]; then
  log_info "Copying AGENTS.md from defaults and reinitializing with opencode"
  cp "${GH_REPO_DEFAULTS_BASE}/my-defaults/AGENTS.md" AGENTS.md
  opencode run --auto \
    "Analyze this repository and rewrite AGENTS.md (currently a generic template) into a concise, repo-specific guide for AI agents. Capture only what an agent would otherwise get wrong: build/lint/test commands, architecture and non-obvious conventions, and gotchas. Do not repeat the generic lint, commit, branch, and PR conventions from the template. Only edit AGENTS.md."
fi

log_info "Completed processing ${REPOSITORY}"
