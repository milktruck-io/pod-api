require "test_helper"

class SeedsTest < ActiveSupport::TestCase
  test "demo data, with its published password, never reaches production" do
    Rails.env = "production"
    assert_no_difference([ "Organization.count", "Advertiser.count", "Campaign.count" ]) do
      load Rails.root.join("db/seeds.rb")
    end
  ensure
    Rails.env = "test"
  end
end
