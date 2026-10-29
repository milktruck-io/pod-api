class Content < ApplicationRecord
  belongs_to :campaign, foreign_key: :campaigns_id, inverse_of: :contents, optional: true

  validates :title, presence: true
  validates :date, presence: true
end
