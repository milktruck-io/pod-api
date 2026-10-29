class CreateAdvertisers < ActiveRecord::Migration[8.1]
  def change
    create_table :advertisers do |t|
      t.string :name
      t.string :email, null: false
      t.string :password_digest, null: false
      
      t.references :organization, foreign_key: true

      t.timestamps
    end
  end
end
