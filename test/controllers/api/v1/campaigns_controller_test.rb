require "test_helper"

module Api
  module V1
    class CampaignsControllerTest < ActionDispatch::IntegrationTest
      setup do
        @active = campaigns(:one)
        @draft = campaigns(:two)
      end

      def json
        JSON.parse(response.body)
      end

      test "index returns every campaign, drafts included" do
        get api_v1_campaigns_url
        assert_response :success
        assert_equal Campaign.count, json.size
        assert_includes json.map { |c| c["status"] }, "draft"
      end

      test "marketplace scope returns only active campaigns" do
        get api_v1_campaigns_url(scope: "marketplace")
        assert_response :success
        assert_equal [ "active" ], json.map { |c| c["status"] }.uniq
        refute_includes json.map { |c| c["id"] }, @draft.id
      end

      test "marketplace scope orders newest first" do
        recent = Campaign.create!(
          name: "Just listed", description: "Brand new.", value: 100.0,
          status: "active", published_at: Time.current, organizations_id: 1
        )
        get api_v1_campaigns_url(scope: "marketplace")
        assert_equal recent.id, json.first["id"]
      end

      test "index can be scoped to one organization" do
        other = Campaign.create!(
          name: "Someone else's campaign", description: "Not ours.", value: 500.0,
          status: "active", organizations_id: 2
        )

        get api_v1_campaigns_url(organization_id: 1)
        assert_response :success
        refute_includes json.map { |c| c["id"] }, other.id
        assert_includes json.map { |c| c["id"] }, @active.id
      end

      test "show serializes the array fields and the organization" do
        get api_v1_campaign_url(@active)
        assert_response :success
        assert_equal @active.name, json["name"]
        assert_equal [ "Technology", "Music" ], json["genres"]
        assert_equal [ "Spotify", "YouTube" ], json["platforms"]
        assert_equal "Northbound Audio", json.dig("organization", "name")
        assert_not_nil json["listed_at"]
      end

      test "create stores the marketplace fields" do
        assert_difference("Campaign.count", 1) do
          post api_v1_campaigns_url, as: :json, params: { campaign: {
            name: "Meridian single-origin",
            description: "A rotating subscription from one farm at a time.",
            value: 1900.0,
            status: "active",
            genres: [ "Comedy" ],
            mediums: [ "Podcast" ],
            platforms: [ "Spotify" ],
            audience_size: "1k–10k",
            requirements: [ "Use the code MERIDIAN" ],
            organizations_id: 1
          } }
        end

        assert_response :created
        assert_equal [ "Comedy" ], json["genres"]
        assert_equal [ "Use the code MERIDIAN" ], json["requirements"]
        assert_equal "active", json["status"]
      end

      test "create stamps published_at when the campaign goes live" do
        post api_v1_campaigns_url, as: :json, params: { campaign: {
          name: "Live now", description: "Goes straight to the marketplace.",
          value: 800.0, status: "active", organizations_id: 1
        } }
        assert_response :created
        assert_not_nil json["published_at"]
      end

      test "create leaves published_at empty for a draft" do
        post api_v1_campaigns_url, as: :json, params: { campaign: {
          name: "Still thinking", description: "Not ready.",
          value: 800.0, status: "draft", organizations_id: 1
        } }
        assert_response :created
        assert_nil json["published_at"]
      end

      test "create reports validation errors as messages" do
        assert_no_difference("Campaign.count") do
          post api_v1_campaigns_url, as: :json, params: { campaign: { name: "", description: "", value: -5 } }
        end

        assert_response :unprocessable_content
        assert_equal "invalid", json["error"]
        assert_includes json["messages"], "Name can't be blank"
      end

      test "update does not clobber arrays it was not given" do
        patch api_v1_campaign_url(@active), as: :json, params: { campaign: { name: "Renamed" } }
        assert_response :success
        assert_equal "Renamed", json["name"]
        assert_equal [ "Technology", "Music" ], json["genres"], "genres should survive a partial update"
      end

      test "update can publish a draft" do
        patch api_v1_campaign_url(@draft), as: :json, params: { campaign: { status: "active" } }
        assert_response :success
        assert_equal "active", json["status"]
        assert_not_nil json["published_at"]
      end

      test "pausing an active campaign hides it from the marketplace" do
        patch api_v1_campaign_url(@active), as: :json, params: { campaign: { status: "paused" } }
        assert_response :success
        assert_equal "paused", json["status"]

        get api_v1_campaigns_url(scope: "marketplace")
        refute_includes json.map { |c| c["id"] }, @active.id
      end

      test "pausing keeps the original listing date, so republishing doesn't look new" do
        listed_at = @active.published_at
        assert_not_nil listed_at

        patch api_v1_campaign_url(@active), as: :json, params: { campaign: { status: "paused" } }
        assert_equal listed_at.to_i, Time.parse(json["published_at"]).to_i, "published_at should survive a pause"

        patch api_v1_campaign_url(@active), as: :json, params: { campaign: { status: "active" } }
        assert_equal "active", json["status"]
        assert_equal listed_at.to_i, Time.parse(json["published_at"]).to_i, "republishing should not restamp it"
      end

      test "a paused campaign still belongs to its organization's manage list" do
        patch api_v1_campaign_url(@active), as: :json, params: { campaign: { status: "paused" } }

        get api_v1_campaigns_url(organization_id: 1)
        assert_includes json.map { |c| c["id"] }, @active.id, "pausing must not remove it from the advertiser view"
      end

      test "a status outside the known set is refused" do
        patch api_v1_campaign_url(@active), as: :json, params: { campaign: { status: "archived" } }
        assert_response :unprocessable_content
        assert_equal "active", @active.reload.status
      end

      test "destroy removes the campaign" do
        assert_difference("Campaign.count", -1) do
          delete api_v1_campaign_url(@draft)
        end
        assert_response :no_content
      end

      test "a missing campaign is a 404, not a 500" do
        get api_v1_campaign_url(id: 999_999)
        assert_response :not_found
        assert_equal "not_found", json["error"]
      end
    end
  end
end
