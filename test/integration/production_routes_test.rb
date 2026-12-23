require "test_helper"

# Production may serve only routes that have a login or are safe without one.
# A new public route has to be added here on purpose.
class ProductionRoutesTest < ActionDispatch::IntegrationTest
  ALLOWED = %r{\A/(up|mcp|api/v1/admin/.+|api/v1/creators|oauth/.+|connect/sign_in|connect/google_sign_in(/new)?|\.well-known/oauth-.+)\z}

  # Added by Rails and Turbo. There are no Action Cable channels, and Turbo's pages are blank.
  FRAMEWORK = %r{\A/(cable|(recede|resume|refresh)_historical_location)\z}

  setup do
    @public_url = ENV["POD_API_PUBLIC_URL"]
    ENV["POD_API_PUBLIC_URL"] = "http://localhost:3000"
    draw_routes_as "production"
  end

  teardown do
    ENV["POD_API_PUBLIC_URL"] = @public_url
    draw_routes_as "test"
  end

  test "production has no routes without a login" do
    paths = Rails.application.routes.routes.map { |route| route.path.spec.to_s.delete_suffix("(.:format)") }
    # Rails' own routes are set by config/environments, which this test can't switch.
    paths.reject! { |path| path.start_with?("/rails/") }

    assert_includes paths, "/api/v1/admin/leads"
    assert_includes paths, "/mcp"
    assert_empty paths.grep_v(Regexp.union(ALLOWED, FRAMEWORK))
  end

  test "the frontends' API and the scaffolds are not found" do
    %w[/campaigns /creators /advertisers /contents /organizations
       /api/v1/campaigns /api/v1/organizations /api/v1/metadata].each do |path|
      get path
      assert_response :not_found, path
    end

    assert_no_difference("ActiveStorage::Blob.count") { post "/api/v1/uploads" }
    assert_response :not_found
  end

  test "the waitlist takes applications, and nothing else can be done with creators" do
    assert_difference("Creator.count", 1) do
      post "/api/v1/creators", params: { creator: { name: "Jordan", email: "jordan@fieldnotes.fm" } }, as: :json
    end
    assert_response :created

    id = Creator.last.id
    get "/api/v1/creators"
    assert_response :not_found
    %i[get patch delete].each do |verb|
      %W[/api/v1/creators/#{id} /creators/#{id}].each do |path|
        send(verb, path)
        assert_response :not_found, "#{verb} #{path}"
      end
    end
  end

  private
    def draw_routes_as(env)
      Rails.env = env
      Rails.application.reload_routes!
      # The first reload can leave the routes to be drawn again on next use, after the environment is back to test.
      Rails.application.reload_routes_unless_loaded
    ensure
      Rails.env = "test"
    end
end
