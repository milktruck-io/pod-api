module LeadsMcp
  # Checks the token Claude sends with each request. Looking it up every time
  # means a revoked token stops working at once.
  class TokenVerifier
    def verify(value)
      token = Doorkeeper::AccessToken.by_token(value)
      raise MCP::Server::OAuth::InvalidTokenError, "Sign in again." unless token&.accessible?

      token.revoke_previous_refresh_token!
      MCP::Server::OAuth::AccessToken.new(
        token: value,
        client_id: token.application.uid,
        scopes: token.scopes.to_a,
        expires_at: token.expires_at&.to_i,
        subject: token.resource_owner_id.to_s,
        resource: LeadsMcp.url
      )
    end
  end
end
