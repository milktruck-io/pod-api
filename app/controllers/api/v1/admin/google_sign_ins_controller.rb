module Api
  module V1
    module Admin
      # Google sign-in for pod-main. `new` says where to send the browser. pod-main
      # keeps the state and verifier in a cookie, checks the state when Google
      # sends the browser back, then calls `create`.
      class GoogleSignInsController < BaseController
        skip_before_action :require_admin
        before_action :require_google

        # Everyone shares pod-main's address, as in SessionsController.
        rate_limit to: 100, within: 3.minutes, with: -> { render_rate_limited }

        def new
          render json: GoogleSignIn.start(redirect_uri: params.expect(:redirect_uri))
        end

        def create
          admin = GoogleSignIn.admin_for(**params.expect(google: %i[code code_verifier redirect_uri]).to_h.symbolize_keys)
          return render_unauthorized(GoogleSignIn::NOT_AN_ADMIN) unless admin

          render_new_session(admin)
        rescue GoogleSignIn::Error => error
          logger.warn "Google sign-in failed: #{error.message}"
          render json: { error: "google_failed", messages: [ GoogleSignIn::FAILED ] }, status: :bad_gateway
        end

        private

        def require_google
          return if GoogleSignIn.enabled?

          render json: { error: "unavailable", messages: [ GoogleSignIn::OFF ] }, status: :service_unavailable
        end
      end
    end
  end
end
