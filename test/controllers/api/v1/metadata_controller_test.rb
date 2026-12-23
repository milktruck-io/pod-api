require "test_helper"

module Api
  module V1
    class MetadataControllerTest < ActionDispatch::IntegrationTest
      test "serves the wizard vocabulary and the stand-in organization" do
        get api_v1_metadata_url
        assert_response :success

        body = JSON.parse(response.body)
        assert_equal Campaign::STATUSES, body["statuses"]
        assert_equal Campaign::GENRES, body["genres"]
        assert_equal Campaign::MEDIUMS, body["mediums"]
        assert_equal Campaign::PLATFORMS, body["platforms"]
        assert_equal Campaign::AUDIENCE_SIZES, body["audience_sizes"]

        # The marketing site's creator application reads its option lists here.
        assert_equal Creator::PLATFORMS, body["creator_platforms"]
        assert_equal Creator::NICHES, body["creator_niches"]

        # No auth yet, so the advertiser frontend reads its organization from here.
        assert_equal "Northbound Audio", body.dig("demo_organization", "name")
      end
    end
  end
end
