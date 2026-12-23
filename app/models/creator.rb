class Creator < ApplicationRecord
  # Applications from the marketing site arrive without a password — there is no
  # creator login in this build phase, which is why `password_digest` is
  # nullable. `has_secure_password` validates its presence on create by default,
  # so the default validations would reject every application.
  has_secure_password validations: false

  # The vocabulary the creator application offers. Served by /api/v1/metadata so
  # later surfaces read it from one place. The columns are plain strings and
  # nothing validates inclusion: an application is a public form, and storing an
  # answer we didn't anticipate beats turning one away.
  PLATFORMS = [ "YouTube", "Podcast", "Both" ].freeze

  NICHES = [
    "Business", "Entrepreneurship", "Marketing", "Startups", "Technology",
    "AI & Machine Learning", "Crypto & Web3", "Investing", "Personal Finance",
    "Real Estate", "Health & Wellness", "Fitness", "Mental Health", "Education",
    "Science", "History", "Philosophy", "Self-Improvement", "Comedy",
    "True Crime", "News & Current Events", "Society & Culture", "Sports",
    "Film & TV", "Music", "Gaming", "Books & Literature", "Food & Cooking",
    "Travel", "Interview / Long-form", "Storytelling", "Other"
  ].freeze

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true
  validates :email,
            presence: true,
            uniqueness: { case_sensitive: false, message: "has already applied" },
            format: { with: URI::MailTo::EMAIL_REGEXP, message: "must be a full email address", allow_blank: true }

  scope :newest_first, -> { order(created_at: :desc) }
end
