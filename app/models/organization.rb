class Organization < ApplicationRecord
  has_many :campaigns, foreign_key: :organizations_id, inverse_of: :organization, dependent: :destroy
  has_many :advertisers, dependent: :nullify

  validates :name, presence: true
end
