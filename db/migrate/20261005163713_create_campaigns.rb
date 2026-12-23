class CreateCampaigns < ActiveRecord::Migration[8.1]
  def change
    create_table :campaigns do |t|
      t.string :name, null: false
      t.text :description, null: false

      t.float :value, null: false

      t.references :organizations, null: false
      t.timestamps
    end
  end
end
