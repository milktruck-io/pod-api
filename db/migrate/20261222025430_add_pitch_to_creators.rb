class AddPitchToCreators < ActiveRecord::Migration[8.1]
  # "Why do you want to join POD?" — the free-text answer on the marketing
  # site's creator application. The rest of that form already has columns.
  def change
    add_column :creators, :pitch, :text
  end
end
