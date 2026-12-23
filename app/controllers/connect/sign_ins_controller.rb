module Connect
  # Admin sign in, as a step of connecting Claude. Uses the same accounts and
  # sessions as the admin site.
  class SignInsController < BaseController
    # The same limits as Api::V1::Admin::SessionsController.
    rate_limit to: 10, within: 3.minutes, only: :create, name: "account",
               by: -> { [ request.remote_ip, params[:email].to_s.strip.downcase ].join(":") }, with: -> { too_many_attempts }
    rate_limit to: 100, within: 3.minutes, only: :create, name: "address", with: -> { too_many_attempts }

    def show
    end

    def create
      admin = ::Admin.authenticate_by(email: params[:email].to_s, password: params[:password].to_s)
      return try_again("That email and password don't match.", :unauthorized) unless admin

      return_to = session[:return_to]
      reset_session
      session[:admin_token] = AdminSession.start!(admin).token
      if return_to
        redirect_to return_to
      else
        try_again("You're signed in. Go back to Claude and connect again.", :ok)
      end
    end

    # "Use a different account" on the approval page.
    def destroy
      AdminSession.find_live(session[:admin_token])&.destroy! if session[:admin_token]
      session.delete(:admin_token)
      redirect_to connect_sign_in_path
    end

    private
      def too_many_attempts
        try_again("Too many sign-in attempts. Try again in a few minutes.", :too_many_requests)
      end

      def try_again(message, status)
        @message = message
        render :show, status: status
      end
  end
end
