resource "cloudflare_web_analytics_site" "brewwatch_lovable_app" {
  account_id   = local.cloudflare_account_id
  auto_install = false
  host         = "brewwatch.lovable.app"
}

resource "cloudflare_web_analytics_site" "ruzickap_github_io" {
  account_id   = local.cloudflare_account_id
  auto_install = false
  host         = "ruzickap.github.io"
}

# Beacon injected by Cloudflare into the andytrip.xvx.cz EmDash Worker (ruzickap/andytrip.xvx.cz),
# read back by the cloudflare-analytics EmDash plugin
resource "cloudflare_web_analytics_site" "xvx_cz" {
  account_id   = local.cloudflare_account_id
  auto_install = true
  zone_tag     = cloudflare_zone.xvx_cz.id

  # No zone-wide beacon if the rule limiting it to andytrip.xvx.cz fails to apply
  depends_on = [cloudflare_ruleset.xvx_cz_config_settings]
}

# The site's default rule injects the beacon into every xvx.cz hostname; Configuration Rules
# take precedence over Web Analytics rules, so this keeps it to andytrip.xvx.cz only
resource "cloudflare_ruleset" "xvx_cz_config_settings" {
  zone_id     = cloudflare_zone.xvx_cz.id
  name        = "Web Analytics only on andytrip.xvx.cz"
  description = "Disable the Web Analytics beacon on all xvx.cz hostnames except andytrip.xvx.cz"
  kind        = "zone"
  phase       = "http_config_settings"

  # The provider token gets Config Settings Write in the same apply, avoid a 403 race
  depends_on = [cloudflare_account_token.opentofu_cloudflare_github]

  rules = [{
    action = "set_config"
    action_parameters = {
      disable_rum = true
    }
    # The EmDash admin is excluded too, the cloudflare-analytics plugin would count editing as visits
    expression  = "(http.host ne \"andytrip.${cloudflare_zone.xvx_cz.name}\") or starts_with(http.request.uri.path, \"/_emdash\")"
    description = "Disable the Web Analytics beacon outside andytrip.xvx.cz and in its EmDash admin"
    enabled     = true
  }]
}
