require "test_helper"

module Api
  module V1
    module Admin
      class ProfilesControllerTest < ActionDispatch::IntegrationTest
        PASSWORD = "correct horse battery"

        setup { @session = AdminSession.start!(admins(:dana)) }

        def json
          JSON.parse(response.body)
        end

        def save(**profile)
          patch api_v1_admin_profile_url, as: :json, params: { profile: profile },
                headers: { "Authorization" => "Bearer #{@session.token}" }
        end

        test "needs a signed-in admin" do
          patch api_v1_admin_profile_url, as: :json, params: { profile: { name: "X" } }
          assert_response :unauthorized
        end

        test "changes the name without a password and keeps the session" do
          save name: " Dana O. ", email: "dana@example.com"

          assert_response :success
          assert_equal "Dana O.", json.dig("admin", "name")
          assert_nil json["token"]
          assert AdminSession.find_live(@session.token)
        end

        test "changes only the signed-in admin" do
          assert_no_changes -> { admins(:marcus).reload.attributes } do
            save id: admins(:marcus).id, name: "Someone else"
          end
          assert_equal "Someone else", admins(:dana).reload.name
        end

        test "a new email needs the current password" do
          save email: "new@example.com"
          assert_response :unprocessable_content
          assert_equal "wrong_password", json["error"]
          assert_equal "dana@example.com", admins(:dana).reload.email

          save email: "new@example.com", current_password: PASSWORD
          assert_response :success
          assert_equal "new@example.com", admins(:dana).reload.email
        end

        test "a new password needs the current one, not the new one" do
          save password: "a brand new password", current_password: "a brand new password"

          assert_response :unprocessable_content
          assert admins(:dana).reload.authenticate(PASSWORD)
        end

        test "a new password ends other sessions and returns a working token" do
          other = AdminSession.start!(admins(:dana))
          save password: "a brand new password", current_password: PASSWORD

          assert_response :success
          assert AdminSession.find_live(json["token"])
          assert json["expires_at"]
          assert_nil AdminSession.find_live(other.token)
          assert_nil AdminSession.find_live(@session.token)
          assert admins(:dana).reload.authenticate("a brand new password")
        end

        test "refuses a short password, a blank name and a taken email" do
          save password: "short", current_password: PASSWORD
          assert_response :unprocessable_content

          save name: ""
          assert_response :unprocessable_content

          save email: "marcus@example.com", current_password: PASSWORD
          assert_response :unprocessable_content
        end
      end
    end
  end
end
