module LeadsMcp
  # What the lead tools share.
  class Tool < MCP::Tool
    # The most leads one call may add, move or edit.
    MAX_LEADS = 200

    STAGE = { type: "string", enum: Lead::STAGES, description: "The board column." }.freeze

    # What a person can fill in on a lead, besides its stage.
    FIELDS = {
      name: { type: "string", description: "The show or brand name." },
      lead_type: { type: "string", enum: Lead::LEAD_TYPES, description: "creator is a show, advertiser is a brand." },
      niche: { type: "string", description: "What the show or brand is about, such as True crime." },
      contact: { type: "string", description: "The contact person's name." },
      email: { type: "string", description: "The contact's email address." },
      owner_name: { type: "string", description: "The POD team member who looks after this lead." },
      next_step: { type: "string", description: "The next thing to do, in a few words." },
      notes: { type: "string", description: "The description, plus anything useful that has no field of its own." }
    }.freeze

    class << self
      private
        def answer(result)
          MCP::Tool::Response.new([ { type: "text", text: JSON.generate(result) } ], structured_content: result)
        end

        def label(lead)
          { id: lead.id, name: lead.name }
        end
    end
  end
end
