# keep-sorted start block=yes newline_separated=yes
data "aws_ssm_parameter" "app1_xvx_cz_basic_auth_password" {
  name            = "/xvx.cz/app1/BASIC_AUTH_PASSWORD"
  with_decryption = true
}

data "aws_ssm_parameter" "app1_xvx_cz_basic_auth_username" {
  name            = "/xvx.cz/app1/BASIC_AUTH_USERNAME"
  with_decryption = true
}

data "aws_ssm_parameter" "app2_xvx_cz_basic_auth_password" {
  name            = "/xvx.cz/app2/BASIC_AUTH_PASSWORD"
  with_decryption = true
}

data "aws_ssm_parameter" "app2_xvx_cz_basic_auth_username" {
  name            = "/xvx.cz/app2/BASIC_AUTH_USERNAME"
  with_decryption = true
}

data "aws_ssm_parameter" "app3_xvx_cz_basic_auth_password" {
  name            = "/xvx.cz/app3/BASIC_AUTH_PASSWORD"
  with_decryption = true
}

data "aws_ssm_parameter" "app3_xvx_cz_basic_auth_username" {
  name            = "/xvx.cz/app3/BASIC_AUTH_USERNAME"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_andytrip_xvx_cz_actions_secrets_EMDASH_ENCRYPTION_KEY_PREVIEW" {
  name            = "/github/ruzickap/andytrip.xvx.cz/actions-secrets/EMDASH_ENCRYPTION_KEY_PREVIEW"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_andytrip_xvx_cz_actions_secrets_EMDASH_ENCRYPTION_KEY_PROD" {
  name            = "/github/ruzickap/andytrip.xvx.cz/actions-secrets/EMDASH_ENCRYPTION_KEY_PROD"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_container_image_scans_actions_secrets_CONTAINER_IMAGE_SCANS_AWS_ROLE_TO_ASSUME" {
  name            = "/github/ruzickap/container-image-scans/actions-secrets/CONTAINER_IMAGE_SCANS_AWS_ROLE_TO_ASSUME"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_malware_cryptominer_container_actions_secrets_QUAY_CONTAINER_REGISTRY_PASSWORD" {
  name            = "/github/ruzickap/malware-cryptominer-container/actions-secrets/QUAY_CONTAINER_REGISTRY_PASSWORD"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_malware_cryptominer_container_actions_secrets_QUAY_CONTAINER_REGISTRY_USER" {
  name            = "/github/ruzickap/malware-cryptominer-container/actions-secrets/QUAY_CONTAINER_REGISTRY_USER"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_my_git_projects_actions_secrets_MY_AWS_AWS_ROLE_TO_ASSUME" {
  name            = "/github/ruzickap/my-git-projects/actions-secrets/MY_AWS_AWS_ROLE_TO_ASSUME"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_my_git_projects_actions_secrets_cloudflare_zero_trust_access_identity_provider_google_oauth_client_id" {
  name            = "/github/ruzickap/my-git-projects/actions-secrets/cloudflare_zero_trust_access_identity_provider_google_oauth_client_id"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_my_git_projects_actions_secrets_cloudflare_zero_trust_access_identity_provider_google_oauth_client_secret" {
  name            = "/github/ruzickap/my-git-projects/actions-secrets/cloudflare_zero_trust_access_identity_provider_google_oauth_client_secret"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_pre_commit_wizcli_actions_secrets_WIZ_CLIENT_ID" {
  name            = "/github/ruzickap/pre-commit-wizcli/actions-secrets/WIZ_CLIENT_ID"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_pre_commit_wizcli_actions_secrets_WIZ_CLIENT_SECRET" {
  name            = "/github/ruzickap/pre-commit-wizcli/actions-secrets/WIZ_CLIENT_SECRET"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_ruzickap_github_io_actions_secrets_GOOGLE_CLIENT_ID" {
  name            = "/github/ruzickap/ruzickap.github.io/actions-secrets/GOOGLE_CLIENT_ID"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_ruzickap_github_io_actions_secrets_GOOGLE_CLIENT_SECRET" {
  name            = "/github/ruzickap/ruzickap.github.io/actions-secrets/GOOGLE_CLIENT_SECRET"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_ruzickap_github_io_actions_secrets_MY_ATLASSIAN_PERSONAL_TOKEN" {
  name            = "/github/ruzickap/ruzickap.github.io/actions-secrets/MY_ATLASSIAN_PERSONAL_TOKEN"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_ruzickap_github_io_actions_secrets_MY_SLACK_APP_TOKEN" {
  name            = "/github/ruzickap/ruzickap.github.io/actions-secrets/MY_SLACK_APP_TOKEN"
  with_decryption = true
}

data "aws_ssm_parameter" "github_ruzickap_ruzickap_github_io_actions_secrets_MY_SLACK_BOT_SIGNING_SECRET" {
  name            = "/github/ruzickap/ruzickap.github.io/actions-secrets/MY_SLACK_BOT_SIGNING_SECRET"
  with_decryption = true
}

data "aws_ssm_parameter" "github_shared_actions_secrets_DOCKERHUB_CONTAINER_REGISTRY_PASSWORD" {
  name            = "/github/shared/actions-secrets/DOCKERHUB_CONTAINER_REGISTRY_PASSWORD"
  with_decryption = true
}

data "aws_ssm_parameter" "github_shared_actions_secrets_DOCKERHUB_CONTAINER_REGISTRY_USER" {
  name            = "/github/shared/actions-secrets/DOCKERHUB_CONTAINER_REGISTRY_USER"
  with_decryption = true
}

data "aws_ssm_parameter" "github_shared_actions_secrets_MY_COPILOT_GITHUB_TOKEN" {
  name            = "/github/shared/actions-secrets/MY_COPILOT_GITHUB_TOKEN"
  with_decryption = true
}

data "aws_ssm_parameter" "github_shared_actions_secrets_MY_RENOVATE_GITHUB_APP_CLIENT_ID" {
  name            = "/github/shared/actions-secrets/MY_RENOVATE_GITHUB_APP_CLIENT_ID"
  with_decryption = true
}

data "aws_ssm_parameter" "github_shared_actions_secrets_MY_RENOVATE_GITHUB_APP_PRIVATE_KEY" {
  name            = "/github/shared/actions-secrets/MY_RENOVATE_GITHUB_APP_PRIVATE_KEY"
  with_decryption = true
}

data "aws_ssm_parameter" "github_shared_actions_secrets_MY_SLACK_BOT_TOKEN" {
  name            = "/github/shared/actions-secrets/MY_SLACK_BOT_TOKEN"
  with_decryption = true
}

data "aws_ssm_parameter" "github_shared_actions_secrets_MY_SLACK_CHANNEL_ID" {
  name            = "/github/shared/actions-secrets/MY_SLACK_CHANNEL_ID"
  with_decryption = true
}

data "aws_ssm_parameter" "github_shared_actions_secrets_RUZICKA_SBX01_AWS_ROLE_TO_ASSUME" {
  name            = "/github/shared/actions-secrets/RUZICKA_SBX01_AWS_ROLE_TO_ASSUME"
  with_decryption = true
}

data "aws_ssm_parameter" "github_shared_actions_secrets_WIFI_PASSWORD" {
  name            = "/github/shared/actions-secrets/WIFI_PASSWORD"
  with_decryption = true
}

data "aws_ssm_parameter" "github_shared_actions_secrets_WIFI_SSID" {
  name            = "/github/shared/actions-secrets/WIFI_SSID"
  with_decryption = true
}

ephemeral "aws_ssm_parameter" "github_ruzickap_my_git_projects_actions_secrets_gh_token_opentofu_cloudflare_github" {
  arn             = "${local.ssm_parameter_arn_prefix}/github/ruzickap/my-git-projects/actions-secrets/gh_token_opentofu_cloudflare_github"
  with_decryption = true
}

ephemeral "aws_ssm_parameter" "github_ruzickap_my_git_projects_actions_secrets_opentofu_cloudflare_github_api_token" {
  arn             = "${local.ssm_parameter_arn_prefix}/github/ruzickap/my-git-projects/actions-secrets/opentofu_cloudflare_github_api_token"
  with_decryption = true
}

ephemeral "aws_ssm_parameter" "github_ruzickap_my_git_projects_actions_secrets_uptimerobot_api_key" {
  arn             = "${local.ssm_parameter_arn_prefix}/github/ruzickap/my-git-projects/actions-secrets/uptimerobot_api_key"
  with_decryption = true
}

resource "aws_ssm_parameter" "github_ruzickap_andytrip_xvx_cz_CLOUDFLARE_ACCOUNT_ID" {
  #checkov:skip=CKV_AWS_337:Using default AWS-managed KMS key for SecureString is sufficient
  description = "Cloudflare account ID for local deploys of andytrip.xvx.cz (fnox.toml in ruzickap/andytrip.xvx.cz)"
  name        = "/github/ruzickap/andytrip.xvx.cz/CLOUDFLARE_ACCOUNT_ID"
  type        = "SecureString"
  value       = local.cloudflare_account_id
}

resource "aws_ssm_parameter" "github_ruzickap_andytrip_xvx_cz_CLOUDFLARE_API_TOKEN" {
  #checkov:skip=CKV_AWS_337:Using default AWS-managed KMS key for SecureString is sufficient
  description = "Cloudflare deploy token for local deploys of andytrip.xvx.cz (fnox.toml in ruzickap/andytrip.xvx.cz)"
  name        = "/github/ruzickap/andytrip.xvx.cz/CLOUDFLARE_API_TOKEN"
  type        = "SecureString"
  value       = cloudflare_account_token.andytrip_xvx_cz.value
}

resource "aws_ssm_parameter" "github_ruzickap_andytrip_xvx_cz_CLOUDFLARE_WEB_ANALYTICS_API_TOKEN" {
  #checkov:skip=CKV_AWS_337:Using default AWS-managed KMS key for SecureString is sufficient
  description = "Cloudflare Web Analytics read token for the cloudflare-analytics EmDash plugin settings (fnox.toml in ruzickap/andytrip.xvx.cz)"
  name        = "/github/ruzickap/andytrip.xvx.cz/CLOUDFLARE_WEB_ANALYTICS_API_TOKEN"
  type        = "SecureString"
  value       = cloudflare_account_token.andytrip_xvx_cz_web_analytics.value
}

resource "aws_ssm_parameter" "github_ruzickap_andytrip_xvx_cz_CLOUDFLARE_WEB_ANALYTICS_SITE_TAG" {
  #checkov:skip=CKV_AWS_337:Using default AWS-managed KMS key for SecureString is sufficient
  description = "Cloudflare Web Analytics site tag for the cloudflare-analytics EmDash plugin settings (fnox.toml in ruzickap/andytrip.xvx.cz)"
  name        = "/github/ruzickap/andytrip.xvx.cz/CLOUDFLARE_WEB_ANALYTICS_SITE_TAG"
  type        = "SecureString"
  value       = cloudflare_web_analytics_site.xvx_cz.site_tag
}

resource "aws_ssm_parameter" "github_ruzickap_andytrip_xvx_cz_TURNSTILE_SECRET_KEY" {
  #checkov:skip=CKV_AWS_337:Using default AWS-managed KMS key for SecureString is sufficient
  description = "Turnstile secret key for the EmDash forms plugin settings (fnox.toml in ruzickap/andytrip.xvx.cz)"
  name        = "/github/ruzickap/andytrip.xvx.cz/TURNSTILE_SECRET_KEY"
  type        = "SecureString"
  value       = cloudflare_turnstile_widget.andytrip_xvx_cz.secret
}

resource "aws_ssm_parameter" "github_ruzickap_andytrip_xvx_cz_TURNSTILE_SITE_KEY" {
  #checkov:skip=CKV_AWS_337:Using default AWS-managed KMS key for SecureString is sufficient
  description = "Turnstile site key for the EmDash forms plugin settings (fnox.toml in ruzickap/andytrip.xvx.cz)"
  name        = "/github/ruzickap/andytrip.xvx.cz/TURNSTILE_SITE_KEY"
  type        = "SecureString"
  value       = cloudflare_turnstile_widget.andytrip_xvx_cz.sitekey
}

resource "aws_ssm_parameter" "github_ruzickap_ansible_openwrt_gate_bracha_xvx_cz_CLOUDFLARED_TUNNEL_TOKEN" {
  #checkov:skip=CKV_AWS_337:Using default AWS-managed KMS key for SecureString is sufficient
  description = "Cloudflare Tunnel token for cloudflared on the gate-bracha OpenWrt router (used by ansible-openwrt)"
  name        = "/github/ruzickap/ansible-openwrt/gate-bracha.xvx.cz/CLOUDFLARED_TUNNEL_TOKEN"
  type        = "SecureString"
  value       = data.cloudflare_zero_trust_tunnel_cloudflared_token.gate_bracha.token
}

resource "aws_ssm_parameter" "github_ruzickap_ansible_openwrt_gate_xvx_cz_CLOUDFLARED_TUNNEL_TOKEN" {
  #checkov:skip=CKV_AWS_337:Using default AWS-managed KMS key for SecureString is sufficient
  description = "Cloudflare Tunnel token for cloudflared on the gate OpenWrt router (used by ansible-openwrt)"
  name        = "/github/ruzickap/ansible-openwrt/gate.xvx.cz/CLOUDFLARED_TUNNEL_TOKEN"
  type        = "SecureString"
  value       = data.cloudflare_zero_trust_tunnel_cloudflared_token.gate.token
}

resource "aws_ssm_parameter" "github_ruzickap_ansible_raspberry_pi_os_ansible_CLOUDFLARED_TUNNEL_TOKEN" {
  #checkov:skip=CKV_AWS_337:Using default AWS-managed KMS key for SecureString is sufficient
  description = "Cloudflare Tunnel token for cloudflared on the Raspberry Pi (used by ansible-raspberry-pi-os)"
  name        = "/github/ruzickap/ansible-raspberry-pi-os/ansible/CLOUDFLARED_TUNNEL_TOKEN"
  type        = "SecureString"
  value       = data.cloudflare_zero_trust_tunnel_cloudflared_token.raspi.token
}
# keep-sorted end
