require "test_helper"

class CampaignTest < ActiveSupport::TestCase
  test "requires a name, description and a non-negative value" do
    campaign = Campaign.new(organizations_id: 1)
    refute campaign.valid?
    assert_includes campaign.errors.full_messages, "Name can't be blank"
    assert_includes campaign.errors.full_messages, "Description can't be blank"

    campaign.assign_attributes(name: "X", description: "Y", value: -1)
    refute campaign.valid?
    assert_includes campaign.errors.full_messages, "Value must be greater than or equal to 0"
  end

  test "rejects a status outside the known set" do
    campaign = campaigns(:one)
    campaign.status = "archived"
    refute campaign.valid?
  end

  test "marketplace excludes drafts" do
    refute_includes Campaign.marketplace, campaigns(:two)
    assert_includes Campaign.marketplace, campaigns(:one)
  end

  test "publish! stamps published_at once and keeps it on republish" do
    campaign = campaigns(:two)
    assert_nil campaign.published_at

    campaign.publish!
    first_stamp = campaign.published_at
    assert_not_nil first_stamp
    assert campaign.active?

    campaign.publish!
    assert_equal first_stamp, campaign.reload.published_at
  end

  test "listed_at falls back to created_at before publication" do
    assert_equal campaigns(:two).created_at, campaigns(:two).listed_at
    assert_equal campaigns(:one).published_at, campaigns(:one).listed_at
  end

  test "belongs to its organization through organizations_id" do
    assert_equal "Northbound Audio", campaigns(:one).organization.name
  end
end
