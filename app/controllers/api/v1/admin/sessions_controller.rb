module Api
  module V1
    module Admin
      # Admin sign in, "who am I", and sign out.
      class SessionsController < BaseController
        skip_before_action :require_admin, only: :create

        # Slows down password guessing. pod-main signs admins in from its server, so
        # they share one IP address: the tight limit is per account, and the
        # looser one per address covers guessing across many accounts.
        rate_limit to: 10, within: 3.minutes, only: :create, name: "account",
                   by: -> { [ request.remote_ip, attempted_email ].join(":") }, with: -> { render_rate_limited }
        rate_limit to: 100, within: 3.minutes, only: :create, name: "address", with: -> { render_rate_limited }

        def show
          render json: session_json(current_session)
        end

        def create
          email, password = params.expect(session: %i[email password]).values_at(:email, :password)
          admin = ::Admin.authenticate_by(email: email.to_s, password: password.to_s)
          # Same answer for an unknown email, so it can't be used to find admins.
          return render_unauthorized("That email and password don't match.") unless admin

          render_new_session(admin)
        end

        def destroy
          current_session.destroy!
          head :no_content
        end

        private

        def attempted_email
          params.expect(session: %i[email])[:email].to_s.strip.downcase
        end
      end
    end
  end
end
