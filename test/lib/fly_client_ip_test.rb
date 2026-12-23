require "test_helper"
require_relative "../../lib/fly_client_ip"

class FlyClientIpTest < ActiveSupport::TestCase
  APP_ADDRESS = "77.83.142.33"

  test "without it, Rails takes the app's own address for the visitor's" do
    assert_equal APP_ADDRESS, remote_ip(remote_ip_middleware, "HTTP_FLY_CLIENT_IP" => "203.0.113.7")
  end

  test "uses the address Fly saw" do
    assert_equal "203.0.113.7", remote_ip(FlyClientIp.new(remote_ip_middleware), "HTTP_FLY_CLIENT_IP" => "203.0.113.7")
  end

  test "a visitor can't choose an address with the Forwarded header" do
    headers = { "HTTP_FLY_CLIENT_IP" => "203.0.113.7", "HTTP_FORWARDED" => "for=198.51.100.1" }

    assert_equal "203.0.113.7", remote_ip(FlyClientIp.new(remote_ip_middleware), headers)
  end

  test "leaves requests that skip Fly's proxy alone" do
    assert_equal APP_ADDRESS, remote_ip(FlyClientIp.new(remote_ip_middleware))
  end

  private
    def remote_ip_middleware
      ActionDispatch::RemoteIp.new(->(env) { ActionDispatch::Request.new(env).remote_ip })
    end

    def remote_ip(app, headers = {})
      app.call(Rack::MockRequest.env_for("/", { "REMOTE_ADDR" => "127.0.0.1",
        "HTTP_X_FORWARDED_FOR" => "203.0.113.7, #{APP_ADDRESS}" }.merge(headers)))
    end
end
