# Fetch all available permission groups dynamically
data "cloudflare_account_api_token_permission_groups_list" "all" {
  account_id = local.cloudflare_account_id
}

locals {
  # All permission groups from the data source
  all_permission_groups = data.cloudflare_account_api_token_permission_groups_list.all.result

  # Account-scoped permissions map: name -> permission object
  account_permission_name_to_obj = {
    for p in local.all_permission_groups :
    p.name => p
    if length(p.scopes) > 0 && p.scopes[0] == "com.cloudflare.api.account"
  }

  # Zone-scoped permissions map: name -> permission object
  zone_permission_name_to_obj = {
    for p in local.all_permission_groups :
    p.name => p
    if length(p.scopes) > 0 && p.scopes[0] == "com.cloudflare.api.account.zone"
  }
}

################################################################################
# opentofu-cloudflare (ruzickap/my-git-projects/opentofu/cloudflare-github)
################################################################################

locals {
  # Account-scoped permissions
  account_permission_names = [
    # keep-sorted start
    "Access: Apps and Policies Write",
    "Access: Organizations, Identity Providers, and Groups Write",
    "Access: Service Tokens Write",
    "Account API Tokens Write",      # create/manage API tokens via cloudflare_account_token
    "Account Settings Read",         # read account settings for cloudflare_web_analytics_site (https://developers.cloudflare.com/api/python/resources/rum/subresources/site_info/)
    "Account Settings Write",        # modify account settings and list accounts
    "Cloudflare Tunnel Write",       # manage tunnels via cloudflare_zero_trust_tunnel_cloudflared
    "Email Routing Addresses Write", # manage email routing via cloudflare_email_routing_address
    "Pages Write",                   # deploy sites via cloudflare_pages_project
    "Workers Scripts Write",         # manage Workers scripts via cloudflare_workers_script
    "Zero Trust Write",              # manage Zero Trust settings via cloudflare_zero_trust_*
    # keep-sorted end
  ]

  # Zone-scoped permissions
  zone_permission_names = [
    # keep-sorted start
    "Cache Settings Write",        # manage cache rules via cloudflare_ruleset
    "Config Settings Write",       # manage configuration rules via cloudflare_ruleset
    "DNS Write",                   # manage DNS records via cloudflare_dns_record
    "Dynamic URL Redirects Write", # manage dynamic redirect rules via cloudflare_ruleset
    "Response Compression Write",  # manage compression rules via cloudflare_ruleset
    "Workers Routes Write",        # manage Workers Custom Domains via cloudflare_workers_custom_domain
    "Zone Settings Write",         # manage zone settings via cloudflare_zone_setting
    "Zone WAF Write",              # manage rate limiting rules via cloudflare_ruleset
    "Zone Write",                  # manage zones via cloudflare_zone
    # keep-sorted end
  ]
}

# Import block for existing API token (automatically fetched by name)
import {
  to = cloudflare_account_token.opentofu_cloudflare_github
  id = "${local.cloudflare_account_id}/${local.opentofu_cloudflare_github_api_token_id}"
}

# Token for OpenTofu code in ruzickap/my-git-projects/opentofu/cloudflare-github
resource "cloudflare_account_token" "opentofu_cloudflare_github" {
  account_id = local.cloudflare_account_id
  name       = local.opentofu_cloudflare_github_api_token_name

  # Specific permissions based on requirements
  policies = [
    # Account-scoped permissions
    {
      effect = "allow"
      resources = jsonencode({
        "com.cloudflare.api.account.${local.cloudflare_account_id}" = "*"
      })
      permission_groups = [
        for name in local.account_permission_names :
        { id = local.account_permission_name_to_obj[name].id }
      ]
    },
    # Zone-scoped permissions (applies to all zones in the account)
    {
      effect = "allow"
      resources = jsonencode({
        "com.cloudflare.api.account.${local.cloudflare_account_id}" = "*"
      })
      permission_groups = [
        for name in local.zone_permission_names :
        { id = local.zone_permission_name_to_obj[name].id }
      ]
    },
  ]
}

################################################################################
# cloudflare-account-token-andytrip-xvx-cz (ruzickap/andytrip.xvx.cz)
# EmDash CMS deployed by `cf deploy` as a Worker with D1, R2 and KV (Workers Free plan)
################################################################################
resource "cloudflare_account_token" "andytrip_xvx_cz" {
  account_id = local.cloudflare_account_id
  name       = "cloudflare-account-token-andytrip-xvx-cz (ruzickap/andytrip.xvx.cz)"
  policies = [
    {
      effect = "allow"
      resources = jsonencode({
        "com.cloudflare.api.account.${local.cloudflare_account_id}" = "*"
      })
      permission_groups = [
        for name in [
          # keep-sorted start
          "Account Settings Read",
          "D1 Write",
          "Workers KV Storage Write", # SESSION KV namespace added by @astrojs/cloudflare
          "Workers R2 Storage Write",
          "Workers Scripts Write",
          # keep-sorted end
        ] : { id = local.account_permission_name_to_obj[name].id }
      ]
    },
    # Custom domain andytrip.xvx.cz (worker.domains in cloudflare.config.ts), xvx.cz zone only
    {
      effect = "allow"
      resources = jsonencode({
        "com.cloudflare.api.account.zone.${cloudflare_zone.xvx_cz.id}" = "*"
      })
      permission_groups = [
        for name in [
          # keep-sorted start
          "Workers Routes Write", # Custom Domains create their own DNS record
          "Zone Read",
          # keep-sorted end
        ] : { id = local.zone_permission_name_to_obj[name].id }
      ]
    },
  ]
}

################################################################################
# cloudflare-account-token-andytrip-xvx-cz-web-analytics (ruzickap/andytrip.xvx.cz)
# Read-only token for the cloudflare-analytics EmDash plugin (GraphQL Analytics API)
################################################################################
resource "cloudflare_account_token" "andytrip_xvx_cz_web_analytics" {
  account_id = local.cloudflare_account_id
  name       = "cloudflare-account-token-andytrip-xvx-cz-web-analytics (ruzickap/andytrip.xvx.cz)"
  policies = [
    {
      effect = "allow"
      resources = jsonencode({
        "com.cloudflare.api.account.${local.cloudflare_account_id}" = "*"
      })
      permission_groups = [
        { id = local.account_permission_name_to_obj["Account Analytics Read"].id },
      ]
    },
  ]
}

################################################################################
# cloudflare-account-token-pages-<project> (ruzickap/<repository>) - one per Cloudflare Pages project
# https://github.com/ruzickap/<repository>/blob/main/.github/workflows/gh-pages-build.yml
################################################################################
resource "cloudflare_account_token" "pages" {
  for_each   = local.cloudflare_pages_projects
  account_id = local.cloudflare_account_id
  # shortcut: repository = project with "-" -> ".", wrong label for a repository name containing "-"
  name = "cloudflare-account-token-pages-${each.value} (ruzickap/${replace(each.value, "-", ".")})"
  policies = [
    {
      effect = "allow"
      resources = jsonencode({
        "com.cloudflare.api.account.${local.cloudflare_account_id}" = "*"
      })
      permission_groups = [
        { id = local.account_permission_name_to_obj["Pages Write"].id },
      ]
    }
  ]
}
