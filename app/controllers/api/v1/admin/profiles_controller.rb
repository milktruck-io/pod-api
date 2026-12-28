module Api
  module V1
    module Admin
      # The signed-in admin's own account. Changing how they sign in, meaning the
      # email or password, also needs their current password.
      class ProfilesController < BaseController
        EDITABLE = %i[name email password].freeze

        # Slows down guessing the current password from a borrowed session.
        rate_limit to: 10, within: 3.minutes, only: :update,
                   by: -> { current_admin.id }, with: -> { render_rate_limited }

        def update
          admin = current_admin
          admin.assign_attributes(profile_params)
          return render_wrong_password if sign_in_changed?(admin) && !current_password?(admin)

          admin.save!
          # A new password ends every session, this one included, so start another
          # to keep this device signed in.
          return render_new_session(admin) if admin.saved_change_to_password_digest?

          render json: session_json(current_session)
        end

        private

        def profile_params
          params.expect(profile: EDITABLE)
        end

        def sign_in_changed?(admin)
          admin.email_changed? || admin.password_digest_changed?
        end

        # Checks the saved password, not a new one that was just assigned.
        def current_password?(admin)
          given = params.dig(:profile, :current_password).to_s
          BCrypt::Password.new(admin.password_digest_was).is_password?(given)
        end

        def render_wrong_password
          render json: { error: "wrong_password", messages: [ "That isn't your current password." ] },
                 status: :unprocessable_content
        end

        def render_rate_limited
          render json: { error: "rate_limited", messages: [ "Too many attempts. Try again in a few minutes." ] },
                 status: :too_many_requests
        end
      end
    end
  end
end
