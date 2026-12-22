module Api
  module V1
    module Admin
      # The lead tracker board. Moving a card is an update to `stage`.
      class LeadsController < BaseController
        EDITABLE = %i[name lead_type niche stage contact email next_step notes owner_name].freeze
        STAGE_DATES = %i[signed_up_at closed_at stage_changed_at].freeze

        before_action :set_lead, only: %i[show update destroy revert]

        def index
          render json: Lead.board.map { |lead| lead_json(lead) }
        end

        def show
          render json: lead_json(@lead)
        end

        def create
          lead = Lead.create!(lead_params)
          render json: lead_json(lead), status: :created
        end

        def update
          @lead.update!(lead_params)
          render json: lead_json(@lead)
        end

        # Hides the lead but keeps its row, so `restore` can undo it.
        def destroy
          @lead.remove!
          head :no_content
        end

        def restore
          lead = Lead.find(params[:id])
          lead.restore! if lead.removed?
          render json: lead_json(lead)
        end

        # Undoes an edit or a move: send back the old values of what changed.
        # The one place a client may set the stage dates.
        def revert
          @lead.revert!(params.expect(lead: EDITABLE + STAGE_DATES))
          render json: lead_json(@lead)
        end

        private

        def set_lead
          @lead = Lead.kept.find(params[:id])
        end

        def lead_params
          params.expect(lead: EDITABLE)
        end

        def lead_json(lead)
          {
            id: lead.id,
            name: lead.name,
            lead_type: lead.lead_type,
            niche: lead.niche,
            stage: lead.stage,
            contact: lead.contact,
            email: lead.email,
            next_step: lead.next_step,
            notes: lead.notes,
            owner_name: lead.owner_name,
            signed_up_at: lead.signed_up_at,
            closed_at: lead.closed_at,
            stage_changed_at: lead.stage_changed_at,
            created_at: lead.created_at,
            updated_at: lead.updated_at
          }
        end
      end
    end
  end
end
