# A POD team member who can use the admin pages. There is no public signup:
# create one with `bin/rails admins:save`.
class Admin < ApplicationRecord
  has_secure_password
  has_many :sessions, class_name: "AdminSession", dependent: :delete_all

  normalizes :name, with: ->(value) { value.strip }
  normalizes :email, with: ->(value) { value.strip.downcase }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true }
  validates :password, length: { minimum: 12 }, allow_nil: true

  # A new password signs the admin out everywhere.
  after_update -> { sessions.delete_all }, if: :saved_change_to_password_digest?
end
