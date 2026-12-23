class CreateLeads < ActiveRecord::Migration[8.1]
  def change
    create_table :leads do |t|
      # Show or brand. The person we talk to goes in `contact`.
      t.string :name, null: false

      # `type` is reserved by Rails for single-table inheritance.
      t.string :lead_type, null: false

      # The board column. Moving a card updates this value; the row stays put.
      t.string :stage, null: false, default: "outreach"

      t.string :contact
      t.string :email
      t.string :next_step
      t.text :notes

      # Free text until there are admin accounts to reference.
      t.string :owner_name

      # When the lead entered each stage, and its latest move (for ordering).
      t.datetime :signed_up_at
      t.datetime :closed_at
      t.datetime :stage_changed_at, null: false

      # Set when a lead is removed, so the board can undo it.
      t.datetime :removed_at

      t.timestamps
    end

    add_index :leads, [ :stage, :stage_changed_at ]
  end
end
