# Spam protection for the EmDash forms plugin on andytrip.xvx.cz (ruzickap/andytrip.xvx.cz);
# the preview Worker gets a copy of the production database, plugin settings included
resource "cloudflare_turnstile_widget" "andytrip_xvx_cz" {
  account_id = local.cloudflare_account_id
  domains = [
    "andytrip-xvx-cz-preview.mylabs.workers.dev",
    "andytrip.${cloudflare_zone.xvx_cz.name}",
  ]
  mode = "managed"
  name = "andytrip.xvx.cz forms"
}
