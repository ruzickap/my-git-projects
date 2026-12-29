locals {
  # keep-sorted start block=yes newline_separated=yes
  # Mailtrap API tokens for sending emails from mylabs.dev (SMTP password "user: api") - token name => SSM parameter name
  mailtrap_mylabs_dev_api_tokens = {
    # keep-sorted start
    "gate-bracha.xvx.cz (ruzickap/ansible-openwrt)"   = "/github/ruzickap/ansible-openwrt/gate-bracha.xvx.cz/MSMTP_AUTH_PASSWORD"
    "gate.xvx.cz (ruzickap/ansible-openwrt)"          = "/github/ruzickap/ansible-openwrt/gate.xvx.cz/MSMTP_AUTH_PASSWORD"
    "raspi.xvx.cz (ruzickap/ansible-raspberry-pi-os)" = "/github/ruzickap/ansible-raspberry-pi-os/ansible/MSMTP_AUTH_PASSWORD"
    # keep-sorted end
  }

  # Keys of the DNS records Mailtrap asks for - for_each needs static keys (values are unknown until the domain exists)
  mailtrap_mylabs_dev_dns_record_keys = ["dkim1", "dkim2", "dmarc", "link_verification", "verification"]
  # keep-sorted end
}

# keep-sorted start block=yes newline_separated=yes
resource "cloudflare_dns_record" "mylabs_dev_mailtrap" {
  for_each = { for key in local.mailtrap_mylabs_dev_dns_record_keys : key => one([for record in mailtrap_domain.mylabs_dev.dns_records : record if record.key == key]) }

  zone_id = cloudflare_zone.mylabs_dev.id
  comment = "Mailtrap ${each.key}"
  content = each.value.type == "TXT" ? "\"${each.value.value}\"" : each.value.value
  name    = "${trimsuffix(each.value.name, ".${cloudflare_zone.mylabs_dev.name}")}.${cloudflare_zone.mylabs_dev.name}"
  proxied = false
  ttl     = 1
  type    = each.value.type
}

resource "mailtrap_api_token" "mylabs_dev" {
  for_each = local.mailtrap_mylabs_dev_api_tokens

  name       = each.key
  expires_at = "never"
  resources = [{
    resource_type = "domain"
    resource_id   = mailtrap_domain.mylabs_dev.id
    access_level  = 100
  }]
}

resource "mailtrap_domain" "mylabs_dev" {
  domain_name                   = cloudflare_zone.mylabs_dev.name
  auto_unsubscribe_link_enabled = false
  click_tracking_enabled        = false
  open_tracking_enabled         = true

  lifecycle {
    postcondition {
      condition     = sort([for record in self.dns_records : record.key]) == sort(local.mailtrap_mylabs_dev_dns_record_keys)
      error_message = "Mailtrap now asks for DNS records ${jsonencode([for record in self.dns_records : record.key])} - update local.mailtrap_mylabs_dev_dns_record_keys"
    }
  }
}
# keep-sorted end

# Old manual records - moved so each is deleted before its replacement with the same name is created (remove after apply)
moved {
  from = cloudflare_dns_record.mylabs_dev_cname_records["mt-link"]
  to   = cloudflare_dns_record.mylabs_dev_mailtrap["link_verification"]
}

moved {
  from = cloudflare_dns_record.mylabs_dev_cname_records["mt84"]
  to   = cloudflare_dns_record.mylabs_dev_mailtrap["verification"]
}

moved {
  from = cloudflare_dns_record.mylabs_dev_cname_records["rwmt1._domainkey"]
  to   = cloudflare_dns_record.mylabs_dev_mailtrap["dkim1"]
}

moved {
  from = cloudflare_dns_record.mylabs_dev_cname_records["rwmt2._domainkey"]
  to   = cloudflare_dns_record.mylabs_dev_mailtrap["dkim2"]
}

moved {
  from = cloudflare_dns_record.mylabs_dev_txt_records["_dmarc"]
  to   = cloudflare_dns_record.mylabs_dev_mailtrap["dmarc"]
}
