module Api
  module V1
    module Admin
      # Admin sign in, "who am I", and sign out.
      class SessionsController < BaseController
        skip_before_action :require_admin, only: :create

        # Slows down password guessing, per IP address.
        rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
          render json: { error: "rate_limited", messages: [ "Too many sign-in attempts. Try again in a few minutes." ] },
                 status: :too_many_requests
        }

        def show
          render json: session_json(current_session)
        end

        def create
          email, password = params.expect(session: %i[email password]).values_at(:email, :password)
          admin = ::Admin.authenticate_by(email: email.to_s, password: password.to_s)
          # Same answer for an unknown email, so it can't be used to find admins.
          return render_unauthorized("That email and password don't match.") unless admin

          session = AdminSession.start!(admin)
          render json: session_json(session).merge(token: session.token), status: :created
        end

        def destroy
          current_session.destroy!
          head :no_content
        end

        private

        def session_json(session)
          {
            expires_at: session.expires_at,
            admin: { id: session.admin.id, name: session.admin.name, email: session.admin.email }
          }
        end
      end
    end
  end
end
