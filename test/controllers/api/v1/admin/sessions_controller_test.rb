require "test_helper"

module Api
  module V1
    module Admin
      class SessionsControllerTest < ActionDispatch::IntegrationTest
        def json
          JSON.parse(response.body)
        end

        def sign_in(email: "dana@example.com", password: "correct horse battery")
          post api_v1_admin_session_url, as: :json, params: { session: { email: email, password: password } }
        end

        def bearer(token)
          { "Authorization" => "Bearer #{token}" }
        end

        test "signing in returns a token that works" do
          sign_in email: " Dana@Example.com "

          assert_response :created
          assert_equal "Dana", json.dig("admin", "name")
          assert_equal "no-store", response.headers["Cache-Control"]
          refute_includes response.body, "digest"

          get api_v1_admin_session_url, headers: bearer(json["token"])
          assert_response :success
          assert_equal "dana@example.com", json.dig("admin", "email")
          assert_nil json["token"]
        end

        test "a wrong password and an unknown email get the same answer" do
          assert_no_difference("AdminSession.count") do
            sign_in password: "wrong password here"
            assert_response :unauthorized
            wrong_password = response.body

            sign_in email: "nobody@example.com"
            assert_response :unauthorized
            assert_equal wrong_password, response.body
          end
        end

        test "blank, missing or malformed credentials are refused, not a 500" do
          sign_in password: ""
          assert_response :unauthorized

          post api_v1_admin_session_url, as: :json, params: { session: { email: "dana@example.com" } }
          assert_response :unauthorized

          post api_v1_admin_session_url, as: :json, params: { session: { email: { a: 1 }, password: [ "x" ] } }
          assert_includes [ 400, 401 ], response.status

          post api_v1_admin_session_url, as: :json, params: {}
          assert_response :bad_request
        end

        test "signing out ends only this session" do
          other = AdminSession.start!(admins(:dana))
          mine = AdminSession.start!(admins(:dana))

          delete api_v1_admin_session_url, headers: bearer(mine.token)
          assert_response :no_content

          get api_v1_admin_session_url, headers: bearer(mine.token)
          assert_response :unauthorized
          get api_v1_admin_session_url, headers: bearer(other.token)
          assert_response :success
        end

        test "too many attempts are turned away, even with the right password" do
          # The test cache stores nothing, so count here instead.
          counts = Hash.new(0)
          store = SessionsController.cache_store
          store.define_singleton_method(:increment) { |key, *, **| counts[key] += 1 }

          10.times { sign_in password: "wrong password here" }
          sign_in email: "DANA@example.com "
          assert_response :too_many_requests
          assert_equal "rate_limited", json["error"]

          sign_in email: "marcus@example.com"
          assert_response :created, "one account's attempts shouldn't lock out another"
        ensure
          store.singleton_class.remove_method(:increment)
        end
      end
    end
  end
end
