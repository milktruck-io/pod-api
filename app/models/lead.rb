# A creator or advertiser the POD team is courting, tracked on the admin Leads
# board. A lead is not an account: it can exist long before anyone signs up.
class Lead < ApplicationRecord
  # In board order.
  STAGES = %w[outreach signed_up closed].freeze

  LEAD_TYPES = %w[creator advertiser].freeze

  normalizes :name, with: ->(value) { value.strip }
  normalizes :niche, :contact, :email, :next_step, :notes, :owner_name, with: ->(value) { value.strip.presence }

  validates :name, presence: true
  validates :lead_type, inclusion: { in: LEAD_TYPES }
  validates :stage, inclusion: { in: STAGES }

  validates :stage_changed_at, presence: true, on: :revert

  before_save :stamp_stage, if: -> { (new_record? || stage_changed?) && !@reverting }

  # Leads on the board, most recently moved first within each stage.
  scope :kept, -> { where(removed_at: nil) }
  scope :board, -> { kept.order(stage_changed_at: :desc, id: :desc) }

  def removed?
    removed_at.present?
  end

  # Hides the lead from the board but keeps the row, so it can be restored.
  def remove!
    update!(removed_at: Time.current)
  end

  def restore!
    update!(removed_at: nil)
  end

  # Undo a change by putting old values back, stage dates included. An ordinary
  # update can't do this, because moving a lead stamps new dates.
  def revert!(old_values)
    @reverting = true
    assign_attributes(old_values)
    save!(context: :revert)
  ensure
    @reverting = false
  end

  private
    # Entering a stage stamps its date. Moving back clears the dates of the
    # stages after it.
    def stamp_stage
      now = Time.current

      self.stage_changed_at = now
      self.signed_up_at = now if stage == "signed_up"
      self.signed_up_at = nil if stage == "outreach"
      self.closed_at = stage == "closed" ? now : nil
    end
end
