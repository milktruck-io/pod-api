require "test_helper"

# The lead tools, called over HTTP the way Claude calls them.
class LeadsMcpTest < ActionDispatch::IntegrationTest
  setup do
    @lead = leads(:outreach)
    @token = Doorkeeper::AccessToken.create!(
      application: LeadsMcp.claude, resource_owner_id: admins(:dana).id, scopes: "leads", expires_in: 3600
    )
  end

  def rpc(method, params = {}, token: @token.plaintext_token)
    post "/mcp", params: { jsonrpc: "2.0", id: 1, method: method, params: params }.to_json, headers: {
      "Content-Type" => "application/json",
      "Accept" => "application/json, text/event-stream",
      "Host" => "localhost:3000",
      "Authorization" => ("Bearer #{token}" if token)
    }.compact
  end

  def rpc_result
    body = response.body
    body = body[/^data: (.*)$/, 1] if response.media_type == "text/event-stream"
    JSON.parse(body)["result"]
  end

  def use(tool, **arguments)
    rpc "tools/call", { name: tool, arguments: arguments }
    assert_response :success
    refute rpc_result["isError"], rpc_result.inspect
    rpc_result["structuredContent"]
  end

  test "lists the four tools" do
    rpc "tools/list"
    assert_response :success
    assert_equal %w[add_leads edit_leads find_leads move_leads], rpc_result["tools"].map { |tool| tool["name"] }.sort
  end

  test "no token, a wrong token or an expired token is refused, and says where to sign in" do
    expired = Doorkeeper::AccessToken.create!(
      application: LeadsMcp.claude, resource_owner_id: admins(:dana).id, scopes: "leads", expires_in: 60, created_at: 1.hour.ago
    )
    board = AdminSession.start!(admins(:dana))

    [ nil, "nope", expired.plaintext_token, board.token ].each do |token|
      rpc "tools/call", { name: "find_leads", arguments: {} }, token: token
      assert_response :unauthorized
      assert_includes response.headers["WWW-Authenticate"], "/.well-known/oauth-protected-resource/mcp"
      refute_includes response.body, @lead.name
    end
  end

  test "a new password or a deleted admin ends the connection" do
    admins(:dana).update!(password: "a different password")
    rpc "tools/list"
    assert_response :unauthorized

    Doorkeeper::AccessToken.create!(application: LeadsMcp.claude, resource_owner_id: admins(:marcus).id, scopes: "leads")
    assert_difference("Doorkeeper::AccessToken.count", -1) { admins(:marcus).destroy! }
  end

  test "a Claude token doesn't open the admin API" do
    get api_v1_admin_leads_url, headers: { "Authorization" => "Bearer #{@token.plaintext_token}" }
    assert_response :unauthorized
  end

  test "finds leads by text, column and id, without removed ones" do
    assert_equal [ @lead.id ], use("find_leads", search: " NADIA ")["leads"].map { |l| l["id"] }
    assert_equal [ "Marrow Kitchen" ], use("find_leads", stage: "signed_up")["leads"].map { |l| l["name"] }
    assert_equal [ @lead.id ], use("find_leads", ids: [ @lead.id ])["leads"].map { |l| l["id"] }
    assert_equal 0, use("find_leads", search: "%")["total"], "a typed % isn't a wildcard"

    @lead.remove!
    assert_equal 0, use("find_leads", search: "nadia")["total"]
  end

  test "long lists come in pages and leave out notes" do
    @lead.update!(notes: "Met at a conference")
    assert_equal "Met at a conference", use("find_leads", ids: [ @lead.id ])["leads"].first["notes"]

    55.times { |n| Lead.create!(name: "Show #{n}", lead_type: "creator") }
    first = use("find_leads")
    assert_equal [ 58, 50, 50 ], [ first["total"], first["leads"].size, first["next_offset"] ]
    assert first["leads"].none? { |l| l.key?("notes") }

    rest = use("find_leads", offset: 50)
    assert_equal 8, rest["leads"].size
    assert_nil rest["next_offset"]
    assert_empty first["leads"].map { |l| l["id"] } & rest["leads"].map { |l| l["id"] }
  end

  SHEET = [
    { name: "Garage Theory", lead_type: "creator", email: "will@example.com", notes: "Episodes: 40" },
    { name: "Other name", lead_type: "creator", email: "NADIA@example.com" },
    { name: "marrow kitchen", lead_type: "advertiser" },
    { name: "Garage Theory again", lead_type: "creator", email: "Will@example.com" },
    { name: "Mystery" },
    { name: " ", lead_type: "creator" },
    { name: "Closed Co", lead_type: "advertiser", stage: "closed" }
  ].freeze

  test "a preview reports each row and saves nothing" do
    result = nil
    assert_no_difference("Lead.count") { result = use("add_leads", leads: SHEET) }

    assert_equal false, result["saved"]
    assert_equal [ 1, 7 ], result["would_add"].map { |row| row["row"] }
    assert_equal [ [ 2, "email" ], [ 3, "name" ], [ 4, "email" ] ], result["skipped_duplicates"].map { |row| row.values_at("row", "same") }
    assert_equal @lead.id, result["skipped_duplicates"].first.dig("matches", "id")
    assert_equal [ 5, 6 ], result["problems"].map { |row| row["row"] }
    assert_equal [ "Say whether this is a creator or an advertiser" ], result["problems"].first["problems"]
  end

  test "saving adds the good rows, and saving again adds nothing" do
    result = nil
    assert_difference("Lead.count", 2) { result = use("add_leads", leads: SHEET, save: true) }

    added = Lead.find(result["added"].first["id"])
    assert_equal [ "Garage Theory", "creator", "outreach", "Episodes: 40" ], [ added.name, added.lead_type, added.stage, added.notes ]
    assert_not_nil Lead.find(result["added"].last["id"]).closed_at

    assert_no_difference("Lead.count") { use("add_leads", leads: SHEET, save: true) }
  end

  test "a duplicate can be added on purpose, and a shared name is pointed out" do
    twin = { name: @lead.name, lead_type: "creator", email: "someone.else@example.com" }
    assert_equal @lead.id, use("add_leads", leads: [ twin ])["would_add"].first.dig("same_name_as", "id")

    again = { name: "Second show", lead_type: "creator", email: @lead.email, allow_duplicate: true }
    assert_difference("Lead.count", 1) { use("add_leads", leads: [ again ], save: true) }
  end

  test "moves leads and reports the ones it didn't" do
    signed_up = leads(:signed_up)
    result = use("move_leads", ids: [ @lead.id, signed_up.id, 0 ], stage: "signed_up")

    assert_equal [ [ @lead.id, "outreach", "signed_up" ] ], result["moved"].map { |l| l.values_at("id", "from", "to") }
    assert_equal [ signed_up.id ], result["already_there"].map { |l| l["id"] }
    assert_equal [ 0 ], result["not_found"]
    assert_equal "signed_up", @lead.reload.stage
    assert_not_nil @lead.signed_up_at
    assert_equal @lead.id, Lead.board.first.id
  end

  test "edits only the given fields and reports old and new values" do
    result = use("edit_leads", edits: [
      { id: @lead.id, email: "new@example.com", next_step: "" },
      { id: leads(:signed_up).id, name: "" },
      { id: leads(:closed).id, name: "Deep Field" },
      { id: 0, name: "Nobody" }
    ])

    assert_equal(
      { "email" => { "from" => "nadia@example.com", "to" => "new@example.com" }, "next_step" => { "from" => "Send intro email", "to" => nil } },
      result["edited"].first["changes"]
    )
    assert_equal [ "Marrow Kitchen", [ "Name can't be blank" ] ], result["problems"].first.values_at("name", "problems")
    assert_equal [ leads(:closed).id ], result["unchanged"].map { |l| l["id"] }
    assert_equal [ 0 ], result["not_found"]

    @lead.reload
    assert_equal [ "new@example.com", nil, "Nadia Okafor" ], [ @lead.email, @lead.next_step, @lead.contact ]
    assert_equal "Marrow Kitchen", leads(:signed_up).reload.name
  end

  test "fields outside the schema are refused" do
    [ { stage: "closed" }, { removed_at: "2020-01-01" }, { lead_type: "fan" } ].each do |change|
      rpc "tools/call", { name: "edit_leads", arguments: { edits: [ { id: @lead.id, **change } ] } }
      assert(rpc_result.nil? || rpc_result["isError"], change.inspect)
    end
    assert_equal [ "outreach", "creator", nil ], @lead.reload.slice(:stage, :lead_type, :removed_at).values
  end
end
