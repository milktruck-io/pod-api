module Api
  module V1
    # Single source of truth for the campaign wizard's option lists, so the
    # advertiser and creator frontends can never drift apart on vocabulary.
    class MetadataController < Api::BaseController
      # GET /api/v1/metadata
      def show
        render json: {
          statuses: Campaign::STATUSES,
          genres: Campaign::GENRES,
          mediums: Campaign::MEDIUMS,
          platforms: Campaign::PLATFORMS,
          audience_sizes: Campaign::AUDIENCE_SIZES,
          # The creator application's own vocabulary (marketing site).
          creator_platforms: Creator::PLATFORMS,
          creator_niches: Creator::NICHES,
          # No auth in this build phase, so the advertiser frontend asks the API
          # which organization it is standing in for.
          demo_organization: Organization.order(:id).first&.then { |o| { id: o.id, name: o.name } }
        }
      end
    end
  end
end
