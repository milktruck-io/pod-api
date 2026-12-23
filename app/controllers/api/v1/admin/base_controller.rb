module Api
  module V1
    module Admin
      # Every admin endpoint inherits from this, so it needs a signed-in admin
      # unless it opts out. Send the token as `Authorization: Bearer <token>`.
      class BaseController < Api::BaseController
        include ActionController::HttpAuthentication::Token::ControllerMethods

        before_action :require_admin
        before_action :forbid_caching

        private

        attr_reader :current_session

        def current_admin
          current_session.admin
        end

        def require_admin
          @current_session = authenticate_with_http_token { |token, _options| AdminSession.find_live(token) }
          return if @current_session

          response.set_header("WWW-Authenticate", 'Bearer realm="POD admin"')
          render_unauthorized("Sign in to continue.")
        end

        def forbid_caching
          response.set_header("Cache-Control", "no-store")
        end

        def render_unauthorized(message)
          render json: { error: "unauthorized", messages: [ message ] }, status: :unauthorized
        end
      end
    end
  end
end
