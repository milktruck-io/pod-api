module Connect
  # Google sign-in, as a step of connecting Claude.
  class GoogleSignInsController < BaseController
    before_action { redirect_to connect_sign_in_path unless GoogleSignIn.enabled? }
    rate_limit to: 30, within: 3.minutes, with: -> { sign_in_page("Too many sign-in attempts. Try again in a few minutes.", :too_many_requests) }

    def new
      start = GoogleSignIn.start(redirect_uri: redirect_uri)
      session[:google] = start.slice(:state, :code_verifier)
      redirect_to start[:url], allow_other_host: true
    end

    # Google sends the browser back here.
    def show
      started = session.delete(:google)
      return sign_in_page(GoogleSignIn::FAILED, :bad_request) unless started && params[:code].is_a?(String) && same_state?(started["state"])

      admin = GoogleSignIn.admin_for(code: params[:code], code_verifier: started["code_verifier"], redirect_uri: redirect_uri)
      admin ? finish_sign_in(admin) : sign_in_page(GoogleSignIn::NOT_AN_ADMIN, :unauthorized)
    rescue GoogleSignIn::Error => error
      logger.warn "Google sign-in failed: #{error.message}"
      sign_in_page(GoogleSignIn::FAILED, :bad_gateway)
    end

    private
      def redirect_uri
        "#{LeadsMcp.public_url}#{connect_google_sign_in_path}"
      end

      # Stops another site from finishing a sign-in that this browser didn't start.
      def same_state?(state)
        ActiveSupport::SecurityUtils.secure_compare(state, params[:state].to_s)
      end
  end
end
