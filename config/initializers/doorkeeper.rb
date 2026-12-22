# Sign-in for the leads MCP server (app/mcp). An admin signs in with their POD
# admin login and gives Claude a token for the leads tools, and nothing else.
Doorkeeper.configure do
  orm :active_record
  base_controller "Connect::BaseController"

  resource_owner_authenticator { signed_in_admin || ask_to_sign_in }

  default_scopes :leads
  enforce_configured_scopes

  # Claude is a public client: it has no secret, so PKCE is required.
  grant_flows %w[authorization_code]
  force_pkce
  pkce_code_challenge_methods %w[S256]

  access_token_expires_in 1.hour
  use_refresh_token
  hash_token_secrets

  allow_token_introspection false
end
