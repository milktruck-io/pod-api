module Connect
  # The pages an admin sees while connecting Claude. Doorkeeper's own pages
  # inherit from this too.
  class BaseController < ActionController::Base
    layout "connect"

    # The pages use no scripts, and no other site may put them in a frame.
    # There is no form-action rule: browsers would apply it to the redirect back to Claude.
    content_security_policy do |policy|
      policy.default_src :none
      policy.style_src :unsafe_inline
      policy.base_uri :none
      policy.frame_ancestors :none
    end

    before_action { response.set_header("Cache-Control", "no-store") }

    helper_method :signed_in_admin

    private
      def signed_in_admin
        return @signed_in_admin if defined?(@signed_in_admin)

        token = session[:admin_token]
        @signed_in_admin = token && AdminSession.find_live(token)&.admin
      end

      # Come back to this page after signing in.
      def ask_to_sign_in
        session[:return_to] = request.fullpath if request.get? || request.head?
        redirect_to connect_sign_in_path
      end
  end
end
