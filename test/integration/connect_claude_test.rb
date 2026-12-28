require "test_helper"
require "google_helper"

# Connecting Claude to the leads MCP server, from discovery to a working token.
class ConnectClaudeTest < ActionDispatch::IntegrationTest
  include GoogleHelper

  VERIFIER = "a" * 50
  PASSWORD = "correct horse battery"

  setup { host! "localhost:3000" }

  def json
    JSON.parse(response.body)
  end

  def register(uris = [ LeadsMcp::CLAUDE_CALLBACK ])
    post "/oauth/register", as: :json, params: { client_name: "Claude", redirect_uris: uris }
  end

  def request_params(**changes)
    {
      client_id: "claude", redirect_uri: LeadsMcp::CLAUDE_CALLBACK, response_type: "code", state: "xyz", scope: "leads",
      code_challenge: Base64.urlsafe_encode64(Digest::SHA256.digest(VERIFIER), padding: false), code_challenge_method: "S256",
      resource: LeadsMcp.url
    }.merge(changes).compact
  end

  def sign_in(password: PASSWORD, email: "dana@example.com")
    post "/connect/sign_in", params: { email: email, password: password }
  end

  # Signs in and approves. Returns the code Claude would receive.
  def approve
    register
    get "/oauth/authorize", params: request_params
    sign_in
    post "/oauth/authorize", params: request_params
    assert_response :redirect
    assert response.location.start_with?("#{LeadsMcp::CLAUDE_CALLBACK}?")
    Rack::Utils.parse_query(URI(response.location).query).tap { |query| assert_equal "xyz", query["state"] }["code"]
  end

  def exchange(code, **changes)
    post "/oauth/token", params: {
      grant_type: "authorization_code", code: code, client_id: "claude", redirect_uri: LeadsMcp::CLAUDE_CALLBACK, code_verifier: VERIFIER
    }.merge(changes)
  end

  def refresh(token)
    post "/oauth/token", params: { grant_type: "refresh_token", refresh_token: token, client_id: "claude" }
  end

  def call_mcp(token)
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json, headers: {
      "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream", "Authorization" => "Bearer #{token}"
    }
  end

  test "Claude can find out where to sign in" do
    get "/.well-known/oauth-protected-resource/mcp"
    assert_equal [ "http://localhost:3000/mcp", [ "http://localhost:3000" ] ], json.values_at("resource", "authorization_servers")

    get "/.well-known/oauth-authorization-server"
    assert_equal "http://localhost:3000", json["issuer"]
    assert_equal [ "S256" ], json["code_challenge_methods_supported"]
  end

  test "an admin signs in, approves, and Claude gets a token that works" do
    register
    assert_response :created
    assert_equal "claude", json["client_id"]

    get "/oauth/authorize", params: request_params
    assert_redirected_to "/connect/sign_in"
    follow_redirect!
    assert_response :success

    sign_in
    follow_redirect!
    assert_response :success
    assert_select "strong", "claude.ai"
    assert_select "p", /dana@example.com/
    assert_equal "no-store", response.headers["Cache-Control"]
    assert_includes response.headers["Content-Security-Policy"], "frame-ancestors 'none'"

    post "/oauth/authorize", params: request_params
    exchange Rack::Utils.parse_query(URI(response.location).query)["code"]
    assert_response :success
    assert_equal "leads", json["scope"]

    token = json["access_token"]
    call_mcp token
    assert_response :success
    assert_nil Doorkeeper::AccessToken.find_by(token: token), "tokens should be stored hashed"
  end

  test "refreshing swaps both tokens, and the old refresh token stops working" do
    exchange approve
    first = json
    refresh first["refresh_token"]
    assert_response :success
    second = json
    assert_not_equal first["refresh_token"], second["refresh_token"]

    call_mcp second["access_token"]
    assert_response :success
    refresh first["refresh_token"]
    assert_response :bad_request
    assert_equal "invalid_grant", json["error"]
  end

  test "a new password ends the connection for good" do
    exchange approve
    tokens = json
    admins(:dana).update!(password: "a different password")

    call_mcp tokens["access_token"]
    assert_response :unauthorized
    refresh tokens["refresh_token"]
    assert_equal "invalid_grant", json["error"]
  end

  test "a code works once, and only with the right verifier" do
    code = approve
    exchange code, code_verifier: "b" * 50
    assert_equal "invalid_grant", json["error"]

    code = approve
    exchange code
    assert_response :success
    exchange code
    assert_equal "invalid_grant", json["error"]
  end

  test "a wrong password gives nothing" do
    register
    get "/oauth/authorize", params: request_params
    sign_in password: "wrong password here"
    assert_response :unauthorized
    assert_select "[role=alert]", /don't match/

    assert_no_difference("Doorkeeper::AccessGrant.count") { post "/oauth/authorize", params: request_params }
    assert_redirected_to "/connect/sign_in"
  end

  test "only Claude's address may receive a code" do
    register [ "https://evil.example/callback" ]
    assert_response :bad_request
    register [ LeadsMcp::CLAUDE_CALLBACK, "https://evil.example/callback" ]
    assert_response :bad_request

    approve
    %w[https://evil.example/callback https://claude.ai.evil.example/api/mcp/auth_callback].each do |uri|
      assert_no_difference("Doorkeeper::AccessGrant.count") do
        post "/oauth/authorize", params: request_params(redirect_uri: uri)
      end
      refute response.redirect?
    end
  end

  test "a request without PKCE is refused" do
    approve
    assert_no_difference("Doorkeeper::AccessGrant.count") do
      post "/oauth/authorize", params: request_params(code_challenge: nil, code_challenge_method: nil)
      post "/oauth/authorize", params: request_params(code_challenge: VERIFIER, code_challenge_method: "plain")
    end
  end

  test "cancelling sends Claude an error, not a code" do
    approve
    delete "/oauth/authorize", params: request_params
    assert response.location.start_with?(LeadsMcp::CLAUDE_CALLBACK)
    assert_includes response.location, "error=access_denied"
    refute_includes response.location, "code="
  end

  test "using a different account signs the first one out" do
    approve
    assert_difference("AdminSession.count", -1) { delete "/connect/sign_in" }
    get "/oauth/authorize", params: request_params
    assert_redirected_to "/connect/sign_in"
  end

  test "too many sign-in attempts are turned away" do
    counts = Hash.new(0)
    store = Connect::SignInsController.cache_store
    store.define_singleton_method(:increment) { |key, *, **| counts[key] += 1 }

    10.times { sign_in password: "wrong password here" }
    sign_in email: " DANA@example.com"
    assert_response :too_many_requests
  ensure
    store.singleton_class.remove_method(:increment)
  end

  # Goes to Google and comes back.
  def sign_in_with_google(**changes)
    get "/connect/google_sign_in/new"
    state = Rack::Utils.parse_query(URI(response.location).query)["state"]
    get "/connect/google_sign_in", params: { code: "c", state: state }.merge(changes)
  end

  test "an admin can sign in with Google and carry on connecting" do
    register
    with_google do
      get "/oauth/authorize", params: request_params
      follow_redirect!
      assert_select "button", "Continue with Google"
      sign_in_with_google
      assert response.location.include?("/oauth/authorize?")
      follow_redirect!
      assert_select "p", /dana@example.com/
      assert_equal "http://localhost:3000/connect/google_sign_in", @sent_to_google.sole[:redirect_uri]
    end
  end

  test "Google sign-in refuses strangers and sign-ins this browser didn't start" do
    assert_no_difference("AdminSession.count") do
      with_google(email: "stranger@example.com") { sign_in_with_google }
      assert_response :unauthorized

      with_google do
        sign_in_with_google state: "forged"
        assert_response :bad_request
        get "/connect/google_sign_in", params: { code: "c", state: "" }
        assert_response :bad_request
        assert_empty @sent_to_google
      end
    end
  end

  test "there is no Google button until Google's keys are set" do
    get "/connect/sign_in"
    assert_select "button", text: "Continue with Google", count: 0
    get "/connect/google_sign_in/new"
    assert_redirected_to "/connect/sign_in"
  end
end
