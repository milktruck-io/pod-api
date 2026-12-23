module Api
  module V1
    class CreatorsController < Api::BaseController
      # POST /api/v1/creators
      #
      # The marketing site's "Apply as a creator" form. One completed
      # application is one creator record — there is no separate applications
      # table, and no password until creator login exists.
      def create
        creator = Creator.create!(creator_params)

        render json: creator_json(creator), status: :created
      end

      private

      def creator_params
        params.require(:creator).permit(
          :name, :email, :channel_name, :platform, :audience_size, :genre, :pitch
        )
      end

      def creator_json(creator)
        {
          id: creator.id,
          name: creator.name,
          email: creator.email,
          channel_name: creator.channel_name,
          platform: creator.platform,
          audience_size: creator.audience_size,
          genre: creator.genre,
          pitch: creator.pitch,
          created_at: creator.created_at
        }
      end
    end
  end
end
