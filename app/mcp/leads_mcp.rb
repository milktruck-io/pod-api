# The leads MCP server at /mcp: tools that let an admin's AI assistant find, add,
# move and edit leads. Setup and use are described in docs/leads-mcp.md.
module LeadsMcp
  SCOPE = "leads"

  # Where Claude sends an admin back after sign-in. No other address is allowed.
  CLAUDE_CALLBACK = "https://claude.ai/api/mcp/auth_callback"

  INSTRUCTIONS = <<~TEXT
    Tools for the POD Collective admin lead board. A lead is a creator (a show) or an advertiser (a brand).
    The board has three columns, called stages: outreach, signed_up and closed.
    Use find_leads to get a lead's id before moving or editing it. If more than one lead fits what the person said, ask which one.
    When adding leads, call add_leads without save first, show the person the result, and save only once they agree.
    Never invent details that the person or their file didn't give.
    These tools can't remove leads. The person can do that on the board.
  TEXT

  class << self
    # This server's public address. In production the MCP server stays off until it is set.
    def public_url
      url = ENV["POD_API_PUBLIC_URL"].presence || ("http://localhost:3000" if Rails.env.local?)
      url&.chomp("/")
    end

    def enabled?
      public_url.present?
    end

    def url
      "#{public_url}/mcp"
    end

    def call(env)
      transport.call(env)
    end

    # Tells Claude where to sign in.
    def resource_metadata
      @resource_metadata ||= MCP::Server::OAuth::ProtectedResourceMetadata.new(
        resource: url,
        resource_name: "POD leads",
        authorization_servers: [ public_url ],
        scopes_supported: [ SCOPE ]
      )
    end

    # Claude's entry in the list of apps that may ask for a token.
    def claude
      Doorkeeper::Application.find_or_create_by!(uid: "claude") do |app|
        app.name = "Claude"
        app.redirect_uri = CLAUDE_CALLBACK
        app.scopes = SCOPE
        app.confidential = false
      end
    end

    private
      def transport
        @transport ||= MCP::Server::Transports::StreamableHTTPTransport.new(
          server,
          # Each request stands alone, so any number of server processes can share the work.
          stateless: true,
          serve_subscriptions_listen: false,
          allowed_hosts: [ URI(public_url).host ],
          # Safe because every request needs a token that browsers don't attach by themselves.
          allowed_origins: :any,
          token_verifier: TokenVerifier.new,
          required_scopes: [ SCOPE ],
          resource_metadata: resource_metadata
        )
      end

      def server
        MCP::Server.new(
          name: "pod_leads",
          title: "POD leads",
          version: "1.0.0",
          instructions: INSTRUCTIONS,
          tools: [ FindLeads, AddLeads, MoveLeads, EditLeads ],
          configuration: MCP::Configuration.new(
            # The error's request would hold lead details, so report only the error.
            exception_reporter: ->(error, _context) { Rails.error.report(error, handled: true, source: "leads_mcp") }
          )
        )
      end
  end
end
