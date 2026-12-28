require "test_helper"
require "google_helper"

class GoogleSignInTest < ActiveSupport::TestCase
  include GoogleHelper

  def admin
    GoogleSignIn.admin_for(code: "c", code_verifier: "v", redirect_uri: "https://pod.example/callback")
  end

  test "finds the admin with that email, whatever its case" do
    with_google(email: "Dana@Example.com") { assert_equal admins(:dana), admin }
    assert_equal "v", @sent_to_google.sole[:code_verifier]
  end

  test "someone who isn't an admin gets nothing, and no account" do
    assert_no_difference("Admin.count") { with_google(email: "stranger@example.com") { assert_nil admin } }
  end

  test "trusts only addresses whose mailbox Google runs" do
    with_google(email_verified: false) { assert_nil admin }
    with_google(hd: nil) { assert_nil admin }

    admins(:dana).update!(email: "dana@gmail.com")
    with_google(email: "dana@gmail.com", hd: nil) { assert_equal admins(:dana), admin }
  end

  test "refuses a token for another app, from someone else, or expired" do
    [ { aud: "other" }, { iss: "https://evil.example" }, { exp: 1.minute.ago.to_i } ].each do |claims|
      with_google(**claims) { assert_raises(GoogleSignIn::Error) { admin } }
    end
  end

  test "starts with a new state and a PKCE challenge, and never the verifier or secret" do
    with_google do
      start = GoogleSignIn.start(redirect_uri: "https://pod.example/callback")
      query = Rack::Utils.parse_query(URI(start[:url]).query)
      assert_equal start[:state], query["state"]
      assert_equal Base64.urlsafe_encode64(Digest::SHA256.digest(start[:code_verifier]), padding: false), query["code_challenge"]
      refute_includes start[:url], start[:code_verifier]
      refute_includes start[:url], "s3cret"
      assert_not_equal start[:state], GoogleSignIn.start(redirect_uri: "x")[:state]
    end
  end
end
