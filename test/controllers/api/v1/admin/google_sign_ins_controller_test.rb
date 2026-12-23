require "test_helper"
require "google_helper"

module Api
  module V1
    module Admin
      class GoogleSignInsControllerTest < ActionDispatch::IntegrationTest
        include GoogleHelper

        def json = JSON.parse(response.body)

        def finish
          post api_v1_admin_google_sign_in_url, as: :json,
               params: { google: { code: "c", code_verifier: "v", redirect_uri: "https://pod.example/callback" } }
        end

        test "an admin gets a token that works" do
          with_google { finish }
          assert_response :created
          assert_equal "no-store", response.headers["Cache-Control"]

          get api_v1_admin_session_url, headers: { "Authorization" => "Bearer #{json["token"]}" }
          assert_equal "dana@example.com", json.dig("admin", "email")
        end

        test "anyone else is refused" do
          assert_no_difference("AdminSession.count") { with_google(email: "stranger@example.com") { finish } }
          assert_response :unauthorized
          assert_nil json["token"]
        end

        test "a problem at Google is reported without details" do
          with_google(error: "invalid_grant") { finish }
          assert_response :bad_gateway
          refute_includes response.body, "invalid_grant"
        end

        test "says where to send the browser" do
          with_google { get new_api_v1_admin_google_sign_in_url(redirect_uri: "https://pod.example/callback") }
          assert_response :success
          assert_equal %w[code_verifier state url], json.keys.sort
        end

        test "is off until Google's keys are set" do
          get new_api_v1_admin_google_sign_in_url(redirect_uri: "https://pod.example/callback")
          assert_response :service_unavailable
          finish
          assert_response :service_unavailable
        end
      end
    end
  end
end
