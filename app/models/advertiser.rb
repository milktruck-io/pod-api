class Advertiser < ApplicationRecord
  has_secure_password
  belongs_to :organization
end
