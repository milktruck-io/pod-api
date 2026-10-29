module Api
  module V1
    class CampaignsController < Api::BaseController
      before_action :set_campaign, only: %i[show update destroy]

      # GET /api/v1/campaigns
      # GET /api/v1/campaigns?scope=marketplace
      #
      # The advertiser platform wants every campaign it owns, draft included.
      # The creator marketplace only ever wants the active ones.
      def index
        campaigns =
          if params[:scope] == "marketplace"
            Campaign.marketplace
          else
            Campaign.newest_first
          end

        # The advertiser platform only manages its own organization's campaigns.
        campaigns = campaigns.where(organizations_id: params[:organization_id]) if params[:organization_id].present?

        render json: campaigns.includes(:organization).map { |c| campaign_json(c) }
      end

      # GET /api/v1/campaigns/:id
      def show
        render json: campaign_json(@campaign)
      end

      # POST /api/v1/campaigns
      def create
        campaign = Campaign.new(campaign_params)
        campaign.organization ||= Organization.first || Organization.create!(name: "POD Collective")
        campaign.published_at ||= Time.current if campaign.status == "active"
        campaign.save!

        render json: campaign_json(campaign), status: :created
      end

      # PATCH /api/v1/campaigns/:id
      def update
        @campaign.assign_attributes(campaign_params)
        @campaign.published_at ||= Time.current if @campaign.status == "active"
        @campaign.save!

        render json: campaign_json(@campaign)
      end

      # DELETE /api/v1/campaigns/:id
      def destroy
        @campaign.destroy!
        head :no_content
      end

      private

      def set_campaign
        @campaign = Campaign.find(params[:id])
      end

      def campaign_params
        permitted = params.require(:campaign).permit(
          :name, :description, :value, :status, :audience_size, :organizations_id,
          genres: [], mediums: [], platforms: [], requirements: [], asset_urls: []
        )
        # Array params arrive as nil when the client omits them; don't clobber
        # stored values with nil on a partial update.
        permitted.compact
      end

      def campaign_json(campaign)
        {
          id: campaign.id,
          name: campaign.name,
          description: campaign.description,
          value: campaign.value,
          status: campaign.status,
          genres: campaign.genres,
          mediums: campaign.mediums,
          platforms: campaign.platforms,
          audience_size: campaign.audience_size,
          requirements: campaign.requirements,
          asset_urls: campaign.asset_urls,
          published_at: campaign.published_at,
          listed_at: campaign.listed_at,
          created_at: campaign.created_at,
          updated_at: campaign.updated_at,
          organization: {
            id: campaign.organization&.id,
            name: campaign.organization&.name
          }
        }
      end
    end
  end
end
