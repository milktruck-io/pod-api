module Connect
  # Lets Claude find out how to sign in. These answers are public and hold no secrets.
  class ClientsController < ActionController::API
    # RFC 9728: which sign-in server protects /mcp.
    def resource
      render json: LeadsMcp.resource_metadata.to_h
    end

    # RFC 8414: how that sign-in server works.
    def server
      base = LeadsMcp.public_url
      render json: {
        issuer: base,
        authorization_endpoint: "#{base}/oauth/authorize",
        token_endpoint: "#{base}/oauth/token",
        revocation_endpoint: "#{base}/oauth/revoke",
        registration_endpoint: "#{base}/oauth/register",
        scopes_supported: [ LeadsMcp::SCOPE ],
        response_types_supported: %w[code],
        grant_types_supported: %w[authorization_code refresh_token],
        token_endpoint_auth_methods_supported: %w[none],
        code_challenge_methods_supported: %w[S256]
      }
    end

    # RFC 7591: Claude registers itself before each new connection. Everyone gets
    # the same entry, which can only send people back to Claude.
    def create
      if params[:redirect_uris] == [ LeadsMcp::CLAUDE_CALLBACK ]
        client = LeadsMcp.claude
        render status: :created, json: {
          client_id: client.uid,
          client_id_issued_at: client.created_at.to_i,
          client_name: client.name,
          redirect_uris: [ LeadsMcp::CLAUDE_CALLBACK ],
          grant_types: %w[authorization_code refresh_token],
          response_types: %w[code],
          token_endpoint_auth_method: "none",
          scope: LeadsMcp::SCOPE
        }
      else
        render status: :bad_request, json: {
          error: "invalid_redirect_uri",
          error_description: "Only the Claude web, desktop and mobile apps can connect."
        }
      end
    end
  end
end
