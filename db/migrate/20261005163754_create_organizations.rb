class CreateOrganizations < ActiveRecord::Migration[8.1]
  def change
    create_table :organizations do |t|
      t.string :name, null: false # Organizational layer, no complexity on this object yet.
      t.timestamps
    end
  end
end
