class AddWaitlistFieldsToCreators < ActiveRecord::Migration[8.1]
  def change
    change_table :creators, bulk: true do |t|
      t.string :genre
      t.string :audience_size
    end

    change_column_null :creators, :name, false
  end
end
