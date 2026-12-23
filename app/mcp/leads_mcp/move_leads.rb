module LeadsMcp
  class MoveLeads < Tool
    tool_name "move_leads"
    title "Move leads"
    description <<~TEXT
      Move one or more leads to a column on the board: outreach, signed_up or closed. Leads can move forward or back.
      A moved lead goes to the top of its new column and gets today's date there. Moving back clears the dates of the later columns.
      Leads already in that column are left alone.
    TEXT
    input_schema(
      properties: {
        ids: {
          type: "array", items: { type: "integer" }, minItems: 1, maxItems: MAX_LEADS,
          description: "The leads to move, by id from find_leads."
        },
        stage: STAGE.merge(description: "The column to move them to.")
      },
      required: %w[ids stage],
      additionalProperties: false
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    class << self
      def call(ids:, stage:, server_context: nil)
        moved, already_there = [], []

        found = Lead.transaction do
          Lead.kept.where(id: ids).order(:id).lock.each do |lead|
            next already_there << label(lead) if lead.stage == stage

            moved << label(lead).merge(from: lead.stage, to: stage)
            lead.update!(stage: stage)
          end
        end

        answer({ moved: moved, already_there: already_there, not_found: ids.uniq - found.map(&:id) })
      end
    end
  end
end
