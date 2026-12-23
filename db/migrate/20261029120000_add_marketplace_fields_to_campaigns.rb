class AddMarketplaceFieldsToCampaigns < ActiveRecord::Migration[8.1]
  def change
    change_table :campaigns, bulk: true do |t|
      # Lifecycle. A campaign is only visible on the creator marketplace once active.
      t.string :status, null: false, default: "draft"
      t.datetime :published_at

      # Audience step of the creation wizard.
      t.string :genres, array: true, null: false, default: []
      t.string :mediums, array: true, null: false, default: []
      t.string :platforms, array: true, null: false, default: []
      t.string :audience_size

      # Requirements step: talking points an ad read must hit.
      t.string :requirements, array: true, null: false, default: []

      # Assets step: logos and campaign imagery. Images are uploaded by hand
      # before the demo, so these are plain URLs rather than Active Storage blobs.
      t.string :asset_urls, array: true, null: false, default: []
    end

    add_index :campaigns, :status
  end
end
