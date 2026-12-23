module LeadsMcp
  class FindLeads < Tool
    PAGE = 50
    # Notes can be long, so a longer list leaves them out.
    NOTES_UP_TO = 10
    SEARCHED = %w[name contact email owner_name niche].freeze

    tool_name "find_leads"
    title "Find leads"
    description <<~TEXT
      Search or list leads on the board, most recently moved first. With no filters it lists every lead, #{PAGE} at a time.
      Notes are included when #{NOTES_UP_TO} or fewer leads are returned; a longer list gives has_notes instead.
      Read a lead's notes this way before changing them, because editing replaces the whole text.
    TEXT
    input_schema(
      properties: {
        search: { type: "string", description: "Text to look for in the name, contact, email, owner or niche." },
        ids: { type: "array", items: { type: "integer" }, maxItems: MAX_LEADS, description: "Only these leads." },
        stage: STAGE,
        lead_type: FIELDS[:lead_type],
        offset: { type: "integer", minimum: 0, description: "How many leads to skip, to get the next page." }
      },
      additionalProperties: false
    )
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    class << self
      def call(search: nil, ids: nil, stage: nil, lead_type: nil, offset: 0, server_context: nil)
        leads = Lead.board
        leads = leads.where({ id: ids, stage: stage, lead_type: lead_type }.compact)
        leads = matching(leads, search.strip) if search.present?

        total = leads.count
        page = leads.offset(offset).limit(PAGE).to_a
        next_offset = offset + page.size
        answer({
          total: total,
          leads: page.map { |lead| details(lead, notes: page.size <= NOTES_UP_TO) },
          next_offset: (next_offset if page.any? && next_offset < total)
        }.compact)
      end

      private
        def matching(leads, text)
          pattern = "%#{Lead.sanitize_sql_like(text)}%"
          leads.where(SEARCHED.map { |column| "#{column} ILIKE :pattern" }.join(" OR "), pattern: pattern)
        end

        def details(lead, notes:)
          fields = lead.slice(:id, :stage, *(Tool::FIELDS.keys - [ :notes ]), :created_at, :signed_up_at, :closed_at)
          fields.merge(notes ? { notes: lead.notes } : { has_notes: lead.notes.present? }).compact.as_json
        end
    end
  end
end
