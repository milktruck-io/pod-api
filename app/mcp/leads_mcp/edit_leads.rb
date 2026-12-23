module LeadsMcp
  class EditLeads < Tool
    tool_name "edit_leads"
    title "Edit leads"
    description <<~TEXT
      Change details of one or more leads, such as the name, email, contact or notes. Send only the fields to change.
      A new value replaces the old one completely. To add to notes, read them with find_leads and send the full new text.
      An empty string clears a field, except name and lead_type. The result gives each field's old and new value, so a change can be put back.
      To change the board column, use move_leads.
    TEXT
    input_schema(
      properties: {
        edits: {
          type: "array",
          minItems: 1,
          maxItems: MAX_LEADS,
          items: {
            type: "object",
            properties: { id: { type: "integer", description: "The lead's id from find_leads." }, **FIELDS },
            required: [ "id" ],
            additionalProperties: false
          }
        }
      },
      required: [ "edits" ],
      additionalProperties: false
    )
    annotations(read_only_hint: false, destructive_hint: true, idempotent_hint: true, open_world_hint: false)

    class << self
      # Each lead is saved on its own, so one bad edit doesn't block the rest.
      def call(edits:, server_context: nil)
        result = { edited: [], unchanged: [], problems: [], not_found: [] }
        edits.each { |edit| apply(edit, result) }
        answer(result)
      end

      private
        def apply(edit, result)
          Lead.transaction do
            lead = Lead.kept.lock.find_by(id: edit[:id])
            next result[:not_found] << edit[:id] unless lead

            name = lead.name
            lead.assign_attributes(edit.except(:id))
            next result[:unchanged] << label(lead) unless lead.changed?

            if lead.save
              changes = lead.saved_changes.except("updated_at").transform_values { |old, new| { from: old, to: new } }
              result[:edited] << label(lead).merge(changes: changes)
            else
              result[:problems] << { id: lead.id, name: name, problems: lead.errors.full_messages }
            end
          end
        end
    end
  end
end
