namespace :uploads do
  desc "Purge stored campaign images that no campaign references in asset_urls"
  task purge_orphans: :environment do
    # Uploads are stored as standalone blobs rather than attachments: the
    # ordered campaign.asset_urls list is already the record of which images a
    # campaign uses, and an attachment association would duplicate it without
    # owning the ordering that decides the cover. The trade-off is that deleting
    # a campaign, or removing an image from one, leaves the blob behind — so
    # this task is the sweep.
    referenced = Campaign.pluck(:asset_urls).flatten.compact

    purged = 0
    ActiveStorage::Blob.find_each do |blob|
      # signed_id is deterministic while ActiveStorage.urls_expire_in is nil,
      # so it appears verbatim in any URL we handed out for this blob.
      next if referenced.any? { |url| url.include?(blob.signed_id) }

      blob.purge
      purged += 1
    end

    puts "Purged #{purged} orphaned image#{'s' unless purged == 1}. #{ActiveStorage::Blob.count} still referenced."
  end
end
