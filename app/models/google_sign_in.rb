# Sign in with Google, for people who are already admins. Google proves who
# someone is; only an email in the admins table gets in.
#
# Uses the authorization code flow with PKCE. Off until GOOGLE_CLIENT_ID and
# GOOGLE_CLIENT_SECRET are set.
class GoogleSignIn
  AUTHORIZE_URL = "https://accounts.google.com/o/oauth2/v2/auth"
  TOKEN_URL = "https://oauth2.googleapis.com/token"
  ISSUERS = %w[https://accounts.google.com accounts.google.com].freeze
  TIMEOUT = 5

  NOT_AN_ADMIN = "That Google account isn't a POD admin. Ask the team to add you, or use a different account."
  FAILED = "Google sign-in didn't finish. Try again."
  OFF = "Google sign-in isn't set up yet."

  # Google refused the code, couldn't be reached, or sent something unexpected.
  class Error < StandardError; end

  class << self
    def enabled?
      client_id.present? && client_secret.present?
    end

    # Where to send the browser, and what to keep until it comes back.
    def start(redirect_uri:)
      state = SecureRandom.urlsafe_base64(32)
      verifier = SecureRandom.urlsafe_base64(48)
      query = {
        client_id: client_id, redirect_uri: redirect_uri, response_type: "code", scope: "openid email", state: state,
        code_challenge: Base64.urlsafe_encode64(Digest::SHA256.digest(verifier), padding: false), code_challenge_method: "S256",
        prompt: "select_account"
      }
      { url: "#{AUTHORIZE_URL}?#{query.to_query}", state: state, code_verifier: verifier }
    end

    # The admin whose Google account this is, or nil if they aren't one.
    def admin_for(code:, code_verifier:, redirect_uri:)
      token = fetch_id_token(
        grant_type: "authorization_code", code: code, code_verifier: code_verifier, redirect_uri: redirect_uri,
        client_id: client_id, client_secret: client_secret
      )
      email = trusted_email(claims(token))
      email && Admin.find_by(email: email)
    end

    private
      def client_id = ENV["GOOGLE_CLIENT_ID"]
      def client_secret = ENV["GOOGLE_CLIENT_SECRET"]

      def fetch_id_token(params)
        uri = URI(TOKEN_URL)
        response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
          http.post(uri.path, URI.encode_www_form(params), "Content-Type" => "application/x-www-form-urlencoded")
        end
        body = JSON.parse(response.body)
        # The error code says what to fix, such as redirect_uri_mismatch. It holds no secrets.
        raise Error, "Google answered #{response.code}: #{body["error"]}" unless response.is_a?(Net::HTTPSuccess)

        body["id_token"].to_s
      rescue JSON::ParserError, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, EOFError => error
        raise Error, error.class.name
      end

      # The token came straight from Google over TLS, so Google's docs allow
      # skipping the signature. Never pass one that came through a browser.
      def claims(token)
        claims = JSON.parse(Base64.urlsafe_decode64(token.split(".")[1].to_s))
        valid = ISSUERS.include?(claims["iss"]) && claims["aud"] == client_id && claims["exp"].to_i > Time.current.to_i
        valid ? claims : raise(Error, "Unexpected ID token")
      rescue JSON::ParserError, ArgumentError
        raise Error, "Unreadable ID token"
      end

      # Google vouches for who owns an address today only if it runs the mailbox:
      # Gmail, or a Workspace domain (`hd`).
      def trusted_email(claims)
        email = claims["email"].to_s
        email if claims["email_verified"] == true && (claims["hd"].present? || email.downcase.end_with?("@gmail.com"))
      end
  end
end
