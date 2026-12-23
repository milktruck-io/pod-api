require "test_helper"

class LeadTest < ActiveSupport::TestCase
  test "needs only a name and a type, and starts in outreach" do
    freeze_time do
      lead = Lead.create!(name: "Garage Theory", lead_type: "creator")

      assert_equal "outreach", lead.stage
      assert_equal Time.current, lead.stage_changed_at
      assert_nil lead.signed_up_at
      assert_nil lead.closed_at
    end
  end

  test "rejects a blank name" do
    lead = Lead.new(name: "   ", lead_type: "creator")
    refute lead.valid?
    assert_includes lead.errors.full_messages, "Name can't be blank"
  end

  test "rejects a stage or type outside the known set" do
    refute Lead.new(name: "X", lead_type: "creator", stage: "archived").valid?
    refute Lead.new(name: "X", lead_type: "agency").valid?
    refute Lead.new(name: "X").valid?
  end

  test "trims text and stores blank optional fields as null" do
    lead = Lead.create!(name: "  Unpaved ", lead_type: "creator", niche: " Travel ", contact: " Carmen ", email: "  ")

    assert_equal "Unpaved", lead.name
    assert_equal "Travel", lead.niche
    assert_equal "Carmen", lead.contact
    assert_nil Lead.create!(name: "Unpaved", lead_type: "creator", niche: " ").niche
    assert_nil lead.email
  end

  test "moving forward stamps each stage and keeps the earlier date" do
    lead = leads(:outreach)

    travel_to Time.zone.local(2027, 1, 4, 9) do
      lead.update!(stage: "signed_up")
    end
    travel_to Time.zone.local(2027, 1, 6, 9) do
      lead.update!(stage: "closed")
    end

    lead.reload
    assert_equal Time.zone.local(2027, 1, 4, 9), lead.signed_up_at
    assert_equal Time.zone.local(2027, 1, 6, 9), lead.closed_at
    assert_equal lead.closed_at, lead.stage_changed_at
  end

  test "moving back clears the dates of later stages" do
    lead = leads(:closed)

    lead.update!(stage: "signed_up")
    assert_not_nil lead.signed_up_at
    assert_nil lead.closed_at

    lead.update!(stage: "outreach")
    assert_nil lead.signed_up_at
  end

  test "a lead can be created directly in a later stage" do
    lead = Lead.create!(name: "Small Hours", lead_type: "creator", stage: "closed")

    assert_not_nil lead.closed_at
    assert_nil lead.signed_up_at
  end

  test "editing other fields leaves the stage dates alone" do
    lead = leads(:closed)

    assert_no_changes -> { lead.reload.attributes.slice("signed_up_at", "closed_at", "stage_changed_at") } do
      lead.update!(next_step: "First ad read in January", stage: "closed")
    end
  end

  test "board lists the most recently moved lead first" do
    assert_equal [ leads(:closed), leads(:signed_up), leads(:outreach) ], Lead.board.to_a

    leads(:outreach).update!(stage: "signed_up")
    assert_equal leads(:outreach), Lead.board.first
  end

  test "a removed lead leaves the board and comes back unchanged" do
    lead = leads(:signed_up)

    assert_no_changes -> { lead.reload.attributes.slice("stage", "signed_up_at", "stage_changed_at") } do
      lead.remove!
      assert lead.removed?
      refute_includes Lead.board, lead

      lead.restore!
      assert_includes Lead.board, lead
    end
  end
end
