module LeadsMcp
  class AddLeads < Tool
    tool_name "add_leads"
    title "Add leads"
    description <<~TEXT
      Add leads to the board, up to #{MAX_LEADS} per call. For a spreadsheet, read the file yourself and pass one entry per row,
      matching its columns to these fields. Put useful columns that have no field into notes, as "Column: value".
      Call it without save first. That changes nothing and reports what would happen to each row. Show the person that result,
      then call again with the same leads and save set to true once they agree.
      A row is skipped as a duplicate when its email is already on the board or earlier in the list. A row without an email is compared by name.
      If the file doesn't say whether a lead is a creator or an advertiser, ask the person. Don't guess.
    TEXT
    input_schema(
      properties: {
        leads: {
          type: "array",
          minItems: 1,
          maxItems: MAX_LEADS,
          items: {
            type: "object",
            properties: {
              **FIELDS,
              stage: STAGE.merge(description: "The board column. Leave it out for outreach."),
              allow_duplicate: {
                type: "boolean",
                description: "Add this lead even if it looks like a duplicate. Only when the person says so."
              }
            },
            additionalProperties: false
          }
        },
        save: { type: "boolean", description: "false or left out: preview only. true: add the leads." }
      },
      required: [ "leads" ],
      additionalProperties: false
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    class << self
      def call(leads:, save: false, server_context: nil)
        ready, duplicates, problems = sort_rows(leads)
        Lead.transaction { ready.each { |entry| entry[:lead].save! } } if save

        answer({
          saved: save,
          (save ? :added : :would_add) => ready.map { |entry| ready_row(entry) },
          skipped_duplicates: duplicates,
          problems: problems
        })
      end

      private
        # Rows are numbered from 1, in the order they were given.
        def sort_rows(rows)
          ready, duplicates, problems = [], [], []
          emails, names = known_leads

          rows.each.with_index(1) do |row, number|
            lead = Lead.new(row.except(:allow_duplicate))
            errors = problems_with(lead)
            next problems << { row: number, name: lead.name, problems: errors } if errors.any?

            email, name = lead.email&.downcase, lead.name.downcase
            match = email ? emails[email] : names[name]
            if match && !row[:allow_duplicate]
              duplicates << { row: number, name: lead.name, matches: match, same: email ? "email" : "name" }
              next
            end

            ready << { row: number, lead: lead, same_name_as: names[name] }
            emails[email] ||= { row: number, name: lead.name } if email
            names[name] ||= { row: number, name: lead.name }
          end

          [ ready, duplicates, problems ]
        end

        # Leads already on the board, by lowercase email and by lowercase name.
        def known_leads
          emails, names = {}, {}
          Lead.kept.order(:id).pluck(:id, :name, :email, :stage).each do |id, name, email, stage|
            found = { id: id, name: name, stage: stage }
            emails[email.downcase] ||= found if email.present?
            names[name.downcase] ||= found
          end
          [ emails, names ]
        end

        def problems_with(lead)
          return [] if lead.valid?

          lead.errors.map do |error|
            if error.attribute == :lead_type
              "Say whether this is a creator or an advertiser"
            else
              error.full_message
            end
          end
        end

        def ready_row(entry)
          lead = entry[:lead]
          {
            row: entry[:row], id: lead.id, name: lead.name, lead_type: lead.lead_type, stage: lead.stage,
            contact: lead.contact, email: lead.email, same_name_as: entry[:same_name_as]
          }.compact
        end
    end
  end
end
