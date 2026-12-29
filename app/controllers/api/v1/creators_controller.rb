module Api
  module V1
    class CreatorsController < Api::BaseController
      # Anyone can apply, so cap how fast records can pile up.
      #
      # pod-main sends every application from its own server, so `remote_ip` is
      # the same value for every applicant: this is one bucket for the whole
      # site, not one per visitor. It has to clear the site's real peak, and
      # every attempt spends from it — a handful of visitors mistyping their
      # email used to be enough to turn the form off for everyone else. Keep the
      # ceiling well above plausible launch traffic; it is here to stop a
      # runaway script, not to pace a busy afternoon.
      rate_limit to: 600, within: 10.minutes, only: :create, with: -> { render_rate_limited }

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

      def render_rate_limited
        render json: { error: "rate_limited", messages: [ "We're getting a lot of applications right now. Try again in a few minutes." ] },
               status: :too_many_requests
      end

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
