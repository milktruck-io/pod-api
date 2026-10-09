class CreateContents < ActiveRecord::Migration[8.1]
  def change
    create_table :contents do |t|
      t.string :title, null: false
      t.datetime :date, null: false
      t.string :url
      t.references :campaigns
      t.timestamps
    end
  end
end
 