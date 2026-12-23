class Campaign < ApplicationRecord
  # The campaigns table was scaffolded with `t.references :organizations`, so the
  # column is `organizations_id` rather than Rails' usual `organization_id`.
  belongs_to :organization, foreign_key: :organizations_id, inverse_of: :campaigns

  has_many :contents, foreign_key: :campaigns_id, inverse_of: :campaign, dependent: :nullify

  STATUSES = %w[draft active paused].freeze

  GENRES = [
    "Comedy", "True crime", "News & politics", "Business", "Technology",
    "Health & fitness", "Sports", "Music", "Education", "Arts & culture",
    "Science", "Society & culture"
  ].freeze

  MEDIUMS = [ "Podcast", "Long-form video", "Newsletter", "Live stream" ].freeze

  PLATFORMS = [ "Spotify", "Apple Podcasts", "YouTube", "Substack", "Twitch", "RSS" ].freeze

  AUDIENCE_SIZES = [ "Under 1k", "1k–10k", "10k–50k", "50k–250k", "250k+" ].freeze

  validates :name, presence: true
  validates :description, presence: true
  validates :value, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :status, inclusion: { in: STATUSES }

  scope :active, -> { where(status: "active") }
  scope :newest_first, -> { order(Arel.sql("COALESCE(published_at, created_at) DESC")) }

  # Marketplace listings are the active campaigns, newest first.
  scope :marketplace, -> { active.newest_first }

  def active?
    status == "active"
  end

  # Stamp published_at the first time a campaign goes active.
  def publish!
    update!(status: "active", published_at: published_at || Time.current)
  end

  def listed_at
    published_at || created_at
  end
end
