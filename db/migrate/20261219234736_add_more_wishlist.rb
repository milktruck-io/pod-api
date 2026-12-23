class AddMoreWishlist < ActiveRecord::Migration[8.1]
  def change
    change_table :creators, bulk: true do |t|
      t.string :platform
      t.string :channel_name
    end

    change_column_null :creators, :password_digest, true
  end
end
