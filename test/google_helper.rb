# Stands in for Google's token endpoint.
module GoogleHelper
  CLIENT = { "GOOGLE_CLIENT_ID" => "pod.apps.googleusercontent.com", "GOOGLE_CLIENT_SECRET" => "s3cret" }.freeze

  def with_google(error: nil, **claims)
    claims = {
      iss: "https://accounts.google.com", aud: CLIENT["GOOGLE_CLIENT_ID"], exp: 1.hour.from_now.to_i,
      email: "dana@example.com", email_verified: true, hd: "example.com"
    }.merge(claims).compact
    sent = @sent_to_google = []
    before = ENV.to_h.slice(*CLIENT.keys)
    ENV.update(CLIENT)
    original = GoogleSignIn.method(:fetch_id_token)
    GoogleSignIn.define_singleton_method(:fetch_id_token) do |params|
      sent << params
      raise GoogleSignIn::Error, error if error
      [ "header", Base64.urlsafe_encode64(claims.to_json, padding: false), "signature" ].join(".")
    end
    yield
  ensure
    GoogleSignIn.define_singleton_method(:fetch_id_token, original) if original
    CLIENT.each_key { |key| ENV[key] = before[key] }
  end
end
