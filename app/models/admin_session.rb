# One signed-in admin on one device. The client sends the token with each
# request; only its digest is stored, so a database leak exposes no logins.
class AdminSession < ApplicationRecord
  LIFETIME = 12.hours

  belongs_to :admin

  # The plain token, available only on the instance that created it.
  attr_reader :token

  scope :live, -> { where(expires_at: Time.current..) }

  before_validation :issue_token, on: :create

  def self.start!(admin)
    admin.sessions.where(expires_at: ...Time.current).delete_all
    admin.sessions.create!
  end

  def self.find_live(token)
    live.find_by(token_digest: digest(token))
  end

  def self.digest(token)
    OpenSSL::Digest::SHA256.hexdigest(token)
  end

  private
    def issue_token
      @token = SecureRandom.urlsafe_base64(32)
      self.token_digest = self.class.digest(@token)
      self.expires_at = LIFETIME.from_now
    end
end
