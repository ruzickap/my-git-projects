locals {
  # keep-sorted start block=yes
  all_github_repositories = merge(local.github_repositories_existing, local.github_repositories)
  # Default secrets applied to all GitHub repositories
  github_action_default_secrets = {
    # keep-sorted start
    "MY_SLACK_BOT_TOKEN"  = data.aws_ssm_parameter.github_shared_actions_secrets_MY_SLACK_BOT_TOKEN.value
    "MY_SLACK_CHANNEL_ID" = data.aws_ssm_parameter.github_shared_actions_secrets_MY_SLACK_CHANNEL_ID.value
    # keep-sorted end
  }
  github_repositories = {
    "alba_znamek" = {
      name         = "alba-znamek"
      description  = "Web viewer of a family collection of postage stamp albums"
      homepage_url = "https://ruzickap.github.io/alba-znamek/"
      topics       = ["bun", "philately", "photos", "stamps", "svelte"]
      pages = {
        build_type = "workflow"
      }
    }
    "andytrip_xvx_cz" = {
      name         = "andytrip.xvx.cz"
      description  = "andytrip.xvx.cz - EmDash CMS on Cloudflare Workers"
      homepage_url = "https://andytrip.xvx.cz/"
      topics       = ["astro", "cloudflare-workers", "cms", "emdash", "website"]
      secrets = {
        # keep-sorted start
        # `cf deploy` of the EmDash Worker (D1, R2, custom domain andytrip.xvx.cz)
        "CLOUDFLARE_ACCOUNT_ID" = local.cloudflare_account_id
        "CLOUDFLARE_API_TOKEN"  = cloudflare_account_token.andytrip_xvx_cz.value
        # Read-only Web Analytics token, setting of the cloudflare-analytics EmDash plugin (also in SSM for fnox)
        "CLOUDFLARE_WEB_ANALYTICS_API_TOKEN" = cloudflare_account_token.andytrip_xvx_cz_web_analytics.value
        # deploy.yml sets it as the Worker secret EMDASH_ENCRYPTION_KEY (encrypts EmDash plugin secrets)
        "EMDASH_ENCRYPTION_KEY_PREVIEW" = data.aws_ssm_parameter.github_ruzickap_andytrip_xvx_cz_actions_secrets_EMDASH_ENCRYPTION_KEY_PREVIEW.value
        "EMDASH_ENCRYPTION_KEY_PROD"    = data.aws_ssm_parameter.github_ruzickap_andytrip_xvx_cz_actions_secrets_EMDASH_ENCRYPTION_KEY_PROD.value
        # keep-sorted end
      }
    }
    "claude_courses" = {
      name        = "claude-courses"
      description = "Claude Courses Notes"
      visibility  = "public"
      topics      = ["architect", "claude", "courses", "foundations", "notes"]
    }
    "container_image_scans" = {
      name         = "container-image-scans"
      description  = "Container image scans"
      homepage_url = "https://ruzickap.github.io/container-image-scans/"
      topics       = ["ai-generated", "container", "container-image", "container-security", "cve", "image", "public", "security", "vulnerability"]
      # deploy-web.yml publishes the dashboard to the gh-pages branch
      pages = {
        branch = "gh-pages"
      }
      secrets = {
        # nightly-scans.yml: OIDC role writing to the DynamoDB table (GitHubOidc-ruzickap-container-image-scans, opentofu/aws)
        "CONTAINER_IMAGE_SCANS_AWS_ROLE_TO_ASSUME" = data.aws_ssm_parameter.github_ruzickap_container_image_scans_actions_secrets_CONTAINER_IMAGE_SCANS_AWS_ROLE_TO_ASSUME.value
        "DOCKERHUB_CONTAINER_REGISTRY_PASSWORD"    = data.aws_ssm_parameter.github_shared_actions_secrets_DOCKERHUB_CONTAINER_REGISTRY_PASSWORD.value
        "DOCKERHUB_CONTAINER_REGISTRY_USER"        = data.aws_ssm_parameter.github_shared_actions_secrets_DOCKERHUB_CONTAINER_REGISTRY_USER.value
      }
    }
    "gha_test" = {
      name         = "gha-test"
      description  = "GitHub Action Test repository"
      homepage_url = "https://petr.ruzicka.dev"
      topics       = ["actions", "ci", "gha", "github", "github-action", "test"]
    }
    "k8s_multicluster_gitops" = {
      name        = "k8s-multicluster-gitops"
      description = "Infrastructure as Code for provisioning multiple Kubernetes clusters, managed using GitOps with ArgoCD"
      topics      = ["aks", "argocd", "eks", "gitops", "infrastructure-as-code", "k8s", "k8s-gitops", "kind", "kubernetes", "multi-cluster", "terraform", "vcluster"] # codespell:ignore
    }
    "megalinter_custom_flavor_my_repos" = {
      name        = "megalinter-custom-flavor-my-repos"
      description = "MegaLinter custom flavor bundling the linters used across my repositories"
      topics      = ["custom-flavor", "docker", "github-action", "github-actions", "linter", "linters", "linting", "megalinter"]
    }
    "my_oci_infra" = {
      name        = "my-oci-infra"
      description = "Infrastructure as Code for Oracle Cloud Infrastructure (OCI) - Always Free Ubuntu VM managed by Terraform"
      topics      = ["always-free", "infrastructure-as-code", "oci", "oracle-cloud", "terraform", "ubuntu", "virtual-machine"]
    }
    "my_stocks" = {
      name        = "my-stocks"
      description = "AI-powered analysis of my Interactive Brokers portfolio transactions"
      visibility  = "private"
      topics      = ["ai", "dividends", "finance", "investing", "portfolio", "stocks"]
      secrets = {
        "MY_COPILOT_GITHUB_TOKEN" = data.aws_ssm_parameter.github_shared_actions_secrets_MY_COPILOT_GITHUB_TOKEN.value
      }
    }
    "pre_commit_wizcli" = {
      name        = "pre-commit-wizcli"
      description = "pre-commit hook for WizCLI that checks your code"
      topics      = ["pre-commit", "wiz", "wizcli"]
      secrets = {
        "WIZ_CLIENT_ID"     = data.aws_ssm_parameter.github_ruzickap_pre_commit_wizcli_actions_secrets_WIZ_CLIENT_ID.value
        "WIZ_CLIENT_SECRET" = data.aws_ssm_parameter.github_ruzickap_pre_commit_wizcli_actions_secrets_WIZ_CLIENT_SECRET.value
      }
    }
    "wiz_certification_notes" = {
      name        = "wiz-certification-notes"
      description = "Wiz Certified exams Notes"
      visibility  = "private"
      topics      = ["certification", "notes", "security", "wiz", "wiz-exam", "wiz-exam-preparation"]
    }
  }
  # trivy:ignore:avd-git-0001 Repository is public
  github_repositories_existing = {
    # keep-sorted start block=yes
    "action_my_broken_link_checker" = {
      name        = "action-my-broken-link-checker"
      description = "A GitHub Action for checking broken links"
      topics      = ["actions", "broken-links", "checker", "github-action", "github-actions", "link-checker", "link-checking", "links", "public", "url-checker", "url-checking", "website"]
    }
    "action_my_markdown_link_checker" = {
      name        = "action-my-markdown-link-checker"
      description = "A GitHub Action for checking broken links in Markdown files"
      topics      = ["actions", "broken-links", "checker", "github-action", "github-actions", "link-checker", "link-checking", "links", "markdown", "public", "url-checker", "url-checking", "website"]
    }
    "action_my_markdown_linter" = {
      name        = "action-my-markdown-linter"
      description = "Style checking and linting for Markdown files"
      topics      = ["github-action", "github-actions", "lint", "linter", "linters", "linting", "markdown", "public"]
    }
    "ansible_my_workstation" = {
      name        = "ansible-my_workstation"
      description = "Ansible playbooks to configure my workstation based on Fedora / macOS"
      topics      = ["ansible", "ansible-playbook", "configuration", "fedora", "macos", "public", "workstation"]
    }
    "ansible_openwrt" = {
      name        = "ansible-openwrt"
      description = "Ansible playbooks configuring Openwrt devices (Wi-Fi routers)"
      topics      = ["ansible", "ansible-playbook", "openwrt", "public", "router", "wifi"]
    }
    "ansible_raspberry_pi_os" = {
      name        = "ansible-raspberry-pi-os"
      description = "Configure Raspberry Pi OS (RPi) using Ansible"
      topics      = ["ansible", "grafana", "kodi", "node-exporter", "prometheus", "public", "raspberry-pi", "raspberry-pi-os", "rpi"]
      secrets = {
        "WIFI_PASSWORD" = data.aws_ssm_parameter.github_shared_actions_secrets_WIFI_PASSWORD.value
        "WIFI_SSID"     = data.aws_ssm_parameter.github_shared_actions_secrets_WIFI_SSID.value
      }
    }
    "brewwatch" = {
      name        = "brewwatch"
      description = "A modern web app to discover and track newly added Homebrew packages and casks"
      visibility  = "private"
      topics      = ["brew", "casks", "formulae", "homebrew", "lovable", "packages", "tracker", "watch"]
    }
    "cv" = {
      name        = "cv"
      description = "My CV in LaTeX"
      visibility  = "private"
      topics      = ["cv", "latex", "private", "resume", "texlive"]
    }
    "malware_cryptominer_container" = {
      name         = "malware-cryptominer-container"
      description  = "Container image with malware and crypto miner for testing purposes"
      homepage_url = "https://artifacthub.io/packages/container/malware-cryptominer-container/malware-cryptominer-container"
      topics       = ["container", "crypto", "cryptominer", "dockerfile", "eicar", "image", "malware", "public", "test", "xmrig"]
      secrets = {
        # keep-sorted start
        "DOCKERHUB_CONTAINER_REGISTRY_PASSWORD" = data.aws_ssm_parameter.github_shared_actions_secrets_DOCKERHUB_CONTAINER_REGISTRY_PASSWORD.value
        "DOCKERHUB_CONTAINER_REGISTRY_USER"     = data.aws_ssm_parameter.github_shared_actions_secrets_DOCKERHUB_CONTAINER_REGISTRY_USER.value
        "QUAY_CONTAINER_REGISTRY_PASSWORD"      = data.aws_ssm_parameter.github_ruzickap_malware_cryptominer_container_actions_secrets_QUAY_CONTAINER_REGISTRY_PASSWORD.value
        "QUAY_CONTAINER_REGISTRY_USER"          = data.aws_ssm_parameter.github_ruzickap_malware_cryptominer_container_actions_secrets_QUAY_CONTAINER_REGISTRY_USER.value
        # keep-sorted end
      }
    }
    "my_git_projects" = {
      name        = "my-git-projects"
      description = "My GitHub Projects"
      topics      = ["github", "projects", "templates"]
      secrets = {
        # keep-sorted start
        "MY_AWS_AWS_ROLE_TO_ASSUME"          = data.aws_ssm_parameter.github_ruzickap_my_git_projects_actions_secrets_MY_AWS_AWS_ROLE_TO_ASSUME.value
        "MY_RENOVATE_GITHUB_APP_CLIENT_ID"   = data.aws_ssm_parameter.github_shared_actions_secrets_MY_RENOVATE_GITHUB_APP_CLIENT_ID.value
        "MY_RENOVATE_GITHUB_APP_PRIVATE_KEY" = data.aws_ssm_parameter.github_shared_actions_secrets_MY_RENOVATE_GITHUB_APP_PRIVATE_KEY.value
        # Needed for aws-cloudformation-gh-action.yml
        "RUZICKA_SBX01_AWS_ROLE_TO_ASSUME"      = data.aws_ssm_parameter.github_shared_actions_secrets_RUZICKA_SBX01_AWS_ROLE_TO_ASSUME.value
        "TF_VAR_OPENTOFU_ENCRYPTION_PASSPHRASE" = var.opentofu_encryption_passphrase
        # keep-sorted end
      }
    }
    "old_stuff" = {
      name        = "old_stuff"
      description = "Obsolete and old things"
      topics      = ["bash", "old", "perl", "scripts"]
    }
    "petr_ruzicka_dev" = {
      name         = "petr.ruzicka.dev"
      description  = "Personal page"
      homepage_url = "https://petr.ruzicka.dev/"
      pages = {
        cname  = "petr.ruzicka.dev"
        branch = "gh-pages"
      }
      topics = ["personal", "personal-website", "public", "web", "website"]
      secrets = {
        "CLOUDFLARE_ACCOUNT_ID" = local.cloudflare_account_id
        "CLOUDFLARE_API_TOKEN"  = cloudflare_account_token.pages["petr_ruzicka_dev"].value
      }
    }
    "ruzickap" = {
      name        = "ruzickap"
      description = "GitHub profile repository"
      topics      = ["github", "profile"]
    }
    "ruzickap_github_io" = {
      name            = "ruzickap.github.io"
      description     = "ruzickap.github.io - personal blog 🏠"
      has_discussions = true
      homepage_url    = "https://ruzickap.github.io/"
      pages = {
        branch = "gh-pages"
      }
      topics = ["blog", "github", "github-actions", "jekyll", "markdown", "personal-website", "public", "web", "website"]
      secrets = {
        # keep-sorted start
        # .github/workflows/gh-pages-build.yml (Cloudflare Pages + Analytics)
        "CLOUDFLARE_ACCOUNT_ID"               = local.cloudflare_account_id
        "CLOUDFLARE_API_TOKEN"                = cloudflare_account_token.pages["ruzickap_github_io"].value
        "CLOUDFLARE_WEB_ANALYTICS_SITE_TOKEN" = cloudflare_web_analytics_site.ruzickap_github_io.site_token
        "GOOGLE_CLIENT_ID"                    = data.aws_ssm_parameter.github_ruzickap_ruzickap_github_io_actions_secrets_GOOGLE_CLIENT_ID.value
        "GOOGLE_CLIENT_SECRET"                = data.aws_ssm_parameter.github_ruzickap_ruzickap_github_io_actions_secrets_GOOGLE_CLIENT_SECRET.value
        # .github/workflows/docs-confluence-sync.yml
        "MY_ATLASSIAN_PERSONAL_TOKEN" = data.aws_ssm_parameter.github_ruzickap_ruzickap_github_io_actions_secrets_MY_ATLASSIAN_PERSONAL_TOKEN.value
        "MY_SLACK_APP_TOKEN"          = data.aws_ssm_parameter.github_ruzickap_ruzickap_github_io_actions_secrets_MY_SLACK_APP_TOKEN.value
        "MY_SLACK_BOT_SIGNING_SECRET" = data.aws_ssm_parameter.github_ruzickap_ruzickap_github_io_actions_secrets_MY_SLACK_BOT_SIGNING_SECRET.value
        "MY_SLACK_BOT_TOKEN"          = data.aws_ssm_parameter.github_shared_actions_secrets_MY_SLACK_BOT_TOKEN.value
        # Needed by .github/workflows/post_tests.yml
        "RUZICKA_SBX01_AWS_ROLE_TO_ASSUME" = data.aws_ssm_parameter.github_shared_actions_secrets_RUZICKA_SBX01_AWS_ROLE_TO_ASSUME.value
        # keep-sorted end
      }
    }
    "ruzickovabozena_xvx_cz" = {
      name         = "ruzickovabozena.xvx.cz"
      description  = "ruzickovabozena.xvx.cz"
      homepage_url = "https://ruzickovabozena.xvx.cz/"
      pages = {
        cname  = "ruzickovabozena.xvx.cz"
        branch = "gh-pages"
      }
      topics = ["personal-site", "personal-website", "web", "website"]
    }
    "xvx_cz" = {
      name         = "xvx.cz"
      description  = "xvx.cz"
      homepage_url = "https://xvx.cz/"
      pages = {
        cname  = "xvx.cz"
        branch = "gh-pages"
      }
      topics = ["personal", "personal-website", "public", "web", "website", "xvx", "xvx-cz"]
      secrets = {
        "CLOUDFLARE_ACCOUNT_ID" = local.cloudflare_account_id
        "CLOUDFLARE_API_TOKEN"  = cloudflare_account_token.pages["xvx_cz"].value
      }
    }
    # keep-sorted end
  }
  # keep-sorted end
}

import {
  for_each = local.github_repositories_existing
  id       = each.value.name
  to       = github_repository.this[each.key]
}

# trivy:ignore:AVD-GIT-0003 vulnerability_alerts managed by github_repository_vulnerability_alerts resource
resource "github_repository" "this" {
  #checkov:skip=CKV_GIT_1:Ensure GitHub repository is Private
  #checkov:skip=CKV2_GIT_1:Ensure each Repository has branch protection associated
  for_each = local.all_github_repositories
  # Merge settings
  allow_auto_merge       = false # waits only for required checks; Renovate merges after all checks pass
  allow_merge_commit     = false # disable merge commits, use squash only
  allow_rebase_merge     = false # disable rebase merging
  allow_update_branch    = true  # allow updating PR branches from base branch
  delete_branch_on_merge = true  # auto-delete head branches after merge

  # Repository initialization
  auto_init        = true         # create initial commit with README
  license_template = "apache-2.0" # default license for new repos

  # Repository metadata
  name         = each.value.name
  description  = try(each.value.description, "")
  homepage_url = try(each.value.homepage_url, "")
  visibility   = try(each.value.visibility, "public") # trivy:ignore:AVD-GIT-0001

  # Repository features
  has_discussions = try(each.value.has_discussions, false)
  has_issues      = true  # enable issue tracking
  has_projects    = false # disable GitHub Projects
  has_wiki        = false # disable wiki (prefer docs in repo)

  dynamic "security_and_analysis" {
    for_each = try(each.value.visibility, "") != "private" ? [1] : []
    content {
      secret_scanning {
        status = "enabled"
      }
      secret_scanning_push_protection {
        status = "enabled"
      }
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "github_repository_vulnerability_alerts" "this" {
  for_each   = local.all_github_repositories
  repository = github_repository.this[each.key].name
}

resource "github_repository_pages" "this" {
  for_each   = { for k, v in local.all_github_repositories : k => v if try(v.pages, null) != null }
  repository = github_repository.this[each.key].name
  # "workflow" = deployed by actions/deploy-pages, no source branch
  build_type = try(each.value.pages.build_type, "legacy")
  cname      = try(each.value.pages.cname, null)

  dynamic "source" {
    for_each = try(each.value.pages.branch, null) != null ? [each.value.pages.branch] : []
    content {
      branch = source.value
    }
  }
}

resource "github_workflow_repository_permissions" "this" {
  for_each                         = local.all_github_repositories
  default_workflow_permissions     = "read"
  can_approve_pull_request_reviews = true
  repository                       = github_repository.this[each.key].name
}

resource "github_actions_repository_permissions" "this" {
  for_each             = local.all_github_repositories
  allowed_actions      = "all"
  repository           = github_repository.this[each.key].name
  sha_pinning_required = true
}

resource "github_actions_secret" "this" {
  # checkov:skip=CKV_GIT_4:GitHub encrypts secrets automatically when stored via value
  for_each = {
    for item in flatten([
      for repo_key, repo in local.all_github_repositories : [
        for secret_name, secret_value in merge(local.github_action_default_secrets, lookup(repo, "secrets", {})) : {
          key          = "${repo_key}-${secret_name}"
          repo_key     = repo_key
          secret_name  = secret_name
          secret_value = secret_value
        }
      ]
    ]) : item.key => item
  }
  repository  = github_repository.this[each.value.repo_key].name
  secret_name = each.value.secret_name
  value       = each.value.secret_value
}

# Import existing GitHub Repositories
import {
  for_each = local.github_repositories_existing
  id       = each.value.name
  to       = github_repository_topics.this[each.key]
}

resource "github_repository_topics" "this" {
  for_each   = local.all_github_repositories
  repository = github_repository.this[each.key].name
  topics     = try(each.value.topics, [])
}

resource "github_repository_ruleset" "main" {
  for_each    = { for k, v in local.all_github_repositories : k => v if try(v.visibility != "private", true) }
  name        = "main"
  repository  = github_repository.this[each.key].name
  target      = "branch"
  enforcement = "active"

  # My Renovate App
  # Renovate bot - needs direct access to create update branches
  bypass_actors {
    actor_id    = 199026 # Renovate GitHub App ID
    actor_type  = "Integration"
    bypass_mode = "always" # allow direct pushes without PR
  }

  # Repository admin - can bypass via PR only
  bypass_actors {
    actor_id    = 5 # admin role ID
    actor_type  = "RepositoryRole"
    bypass_mode = "pull_request" # must still use PR workflow
  }

  # Apply ruleset to default branch only
  conditions {
    ref_name {
      exclude = []
      include = ["~DEFAULT_BRANCH"]
    }
  }

  rules {
    # Branch protection rules
    deletion                = true # prevent branch deletion
    non_fast_forward        = true # prevent force pushes
    required_linear_history = true # require linear commit history (no merge commits)
    required_signatures     = true # require signed commits

    # Pull request requirements
    pull_request {
      allowed_merge_methods             = ["squash"] # only allow squash merges
      dismiss_stale_reviews_on_push     = true       # invalidate approvals when new commits are pushed
      require_code_owner_review         = true       # require approval from code owners
      require_last_push_approval        = true       # last pusher cannot self-approve
      required_approving_review_count   = 1          # minimum number of approving reviews
      required_review_thread_resolution = true       # all conversations must be resolved
    }

    # Copilot code review
    copilot_code_review {
    }

    # CI/CD status checks
    required_status_checks {
      strict_required_status_checks_policy = true # branch must be up-to-date before merging
      required_check {
        context = "commit-check"
      }
    }
  }
}
