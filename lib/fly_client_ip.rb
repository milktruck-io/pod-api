# On Fly.io the last address in X-Forwarded-For belongs to the app, not the visitor,
# so Rails would see every visitor as one address and the sign-in limits would be
# shared by everyone. Fly's proxy sets Fly-Client-IP itself, so use that instead.
# Only safe behind Fly's proxy: anywhere else a visitor could send the header.
class FlyClientIp
  def initialize(app)
    @app = app
  end

  def call(env)
    client_ip = env["HTTP_FLY_CLIENT_IP"].presence
    return @app.call(env) unless client_ip

    # Rack prefers Forwarded, which visitors can send themselves.
    @app.call(env.except("HTTP_FORWARDED").merge("HTTP_X_FORWARDED_FOR" => client_ip))
  end
end
