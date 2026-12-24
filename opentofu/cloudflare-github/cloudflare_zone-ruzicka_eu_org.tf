# Zone for ruzicka.eu.org (free domain from https://nic.eu.org/)
# The zone stays "pending" until EU.org approves the delegation to the
# name servers from the "ruzicka_eu_org_name_servers" output.
resource "cloudflare_zone" "ruzicka_eu_org" {
  account = {
    id = local.cloudflare_account_id
  }
  name = "ruzicka.eu.org"
  type = "full"

  lifecycle {
    prevent_destroy = true
  }
}

output "ruzicka_eu_org_name_servers" {
  description = "Cloudflare name servers to submit in the EU.org domain request"
  value       = cloudflare_zone.ruzicka_eu_org.name_servers
}
