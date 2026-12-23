# Demo data for the Campaign Marketplace build. Idempotent — safe to re-run.
#
# Shape the demo expects:
#   - the first organization is the one the advertiser platform stands in for,
#     and it owns at most 2 active campaigns (plus a draft, to show the status chip)
#   - every other organization contributes active campaigns, so the creator
#     marketplace has a reasonable bazaar to browse
#
# Images are left empty on purpose — they get added by hand before the demo.

# Development only: the demo advertiser's password is in this file, and `db:prepare`
# seeds a new database.
return unless Rails.env.local?

def campaign!(org:, name:, description:, value:, status:, genres:, mediums:, platforms:, audience_size:, requirements:, published_ago: nil)
  campaign = Campaign.find_or_initialize_by(name: name, organizations_id: org.id)
  campaign.assign_attributes(
    description: description,
    value: value,
    status: status,
    genres: genres,
    mediums: mediums,
    platforms: platforms,
    audience_size: audience_size,
    requirements: requirements,
    asset_urls: []
  )
  campaign.published_at = published_ago && status == "active" ? published_ago.ago : nil
  campaign.save!
  campaign
end

# --- The advertiser we demo as -------------------------------------------------

northbound = Organization.find_or_create_by!(name: "Northbound Audio")

Advertiser.find_or_initialize_by(email: "demo@northboundaudio.com").tap do |a|
  a.name = "Demo Advertiser"
  a.organization = northbound
  a.password = "podcollective" if a.new_record?
  a.save!
end

campaign!(
  org: northbound,
  name: "Northbound Field Recorder launch",
  description: "We are putting our first hardware product in front of people who record for a living. " \
               "Honest, unscripted reads from hosts who actually use a recorder every week.",
  value: 4800.0,
  status: "active",
  genres: [ "Technology", "Music", "Arts & culture" ],
  mediums: [ "Podcast", "Long-form video" ],
  platforms: [ "Spotify", "Apple Podcasts", "YouTube" ],
  audience_size: "10k–50k",
  requirements: [
    "Mention the 60-day return window",
    "Say the name once at the top and once at the close",
    "Use the code NORTHBOUND",
    "Keep the read under 75 seconds"
  ],
  published_ago: 9.days
)

campaign!(
  org: northbound,
  name: "Studio Sessions winter tour",
  description: "A six-city run of live recordings. We want hosts talking about what it feels like " \
               "to be in a room with an audience again.",
  value: 2600.0,
  status: "active",
  genres: [ "Music", "Arts & culture", "Society & culture" ],
  mediums: [ "Podcast" ],
  platforms: [ "Spotify", "Apple Podcasts", "RSS" ],
  audience_size: "1k–10k",
  requirements: [
    "Name the two closest tour cities to your audience",
    "Mention tickets are capped at 200 per night"
  ],
  published_ago: 3.days
)

campaign!(
  org: northbound,
  name: "Northbound Interface — spring",
  description: "Early draft. The audio interface campaign for spring, still deciding on budget and reads.",
  value: 1500.0,
  status: "draft",
  genres: [ "Technology" ],
  mediums: [ "Podcast" ],
  platforms: [ "Spotify" ],
  audience_size: "Under 1k",
  requirements: []
)

# --- Everyone else, so the marketplace has depth ------------------------------

others = [
  {
    org: "Cedar & Ash",
    name: "Cedar & Ash everyday carry",
    description: "Leather goods made two blocks from where we ship them. We are after hosts whose " \
                 "audiences care where a thing came from.",
    value: 3200.0,
    status: "active",
    genres: [ "Arts & culture", "Society & culture", "Business" ],
    mediums: [ "Podcast", "Newsletter" ],
    platforms: [ "Apple Podcasts", "Substack" ],
    audience_size: "10k–50k",
    requirements: [ "Mention the lifetime repair policy", "No discount code — brand read only" ],
    published_ago: 2.days
  },
  {
    org: "Meridian Coffee",
    name: "Meridian single-origin subscription",
    description: "A rotating subscription from one farm at a time. Reads should sound like a " \
                 "recommendation, not an ad.",
    value: 1900.0,
    status: "active",
    genres: [ "Comedy", "Society & culture", "Health & fitness" ],
    mediums: [ "Podcast" ],
    platforms: [ "Spotify", "Apple Podcasts" ],
    audience_size: "1k–10k",
    requirements: [ "Say the roast rotates monthly", "Use the code MERIDIAN for the first bag free" ],
    published_ago: 5.days
  },
  {
    org: "Ledger",
    name: "Ledger for independent creators",
    description: "Bookkeeping built for people who invoice irregularly. We want hosts who have " \
                 "complained about taxes on air.",
    value: 6500.0,
    status: "active",
    genres: [ "Business", "Technology", "Education" ],
    mediums: [ "Podcast", "Long-form video", "Newsletter" ],
    platforms: [ "YouTube", "Spotify", "Substack" ],
    audience_size: "50k–250k",
    requirements: [
      "Mention it is free under $30k of annual revenue",
      "Disclose that Ledger is not a tax advisor",
      "Keep the read conversational — no script"
    ],
    published_ago: 1.day
  },
  {
    org: "Trailhead Outfitters",
    name: "Trailhead spring thaw",
    description: "Gear for the shoulder season. Looking for outdoor and endurance shows heading " \
                 "into their spring programming.",
    value: 2400.0,
    status: "active",
    genres: [ "Sports", "Health & fitness", "Science" ],
    mediums: [ "Podcast", "Long-form video" ],
    platforms: [ "YouTube", "Apple Podcasts" ],
    audience_size: "10k–50k",
    requirements: [ "Mention the free trail map with any order", "Name one trail you actually use" ],
    published_ago: 7.days
  },
  {
    org: "Quietline",
    name: "Quietline noise-cancelling ANC-2",
    description: "Headphones for people who edit audio all day. We would rather hear criticism " \
                 "on air than a perfect read.",
    value: 5200.0,
    status: "active",
    genres: [ "Technology", "Music", "News & politics" ],
    mediums: [ "Podcast", "Long-form video" ],
    platforms: [ "YouTube", "Spotify" ],
    audience_size: "50k–250k",
    requirements: [
      "State that the review unit was provided free",
      "Mention the 2-year warranty",
      "Compare against whatever you currently use"
    ],
    published_ago: 12.days
  },
  {
    org: "Fieldnote",
    name: "Fieldnote research notebooks",
    description: "Paper notebooks for interview work. A small campaign aimed at journalism and " \
                 "true-crime shows.",
    value: 1200.0,
    status: "active",
    genres: [ "True crime", "News & politics", "Education" ],
    mediums: [ "Podcast" ],
    platforms: [ "Apple Podcasts", "RSS" ],
    audience_size: "1k–10k",
    requirements: [ "Mention the archival paper", "Use the code FIELDNOTE" ],
    published_ago: 16.days
  },
  {
    org: "Harbor Health",
    name: "Harbor Health sleep study",
    description: "A paid sleep study recruiting participants. Reads must stay careful and plain — " \
                 "this is health copy.",
    value: 3900.0,
    status: "active",
    genres: [ "Health & fitness", "Science", "Education" ],
    mediums: [ "Podcast", "Newsletter" ],
    platforms: [ "Spotify", "Substack" ],
    audience_size: "10k–50k",
    requirements: [
      "Read the eligibility line verbatim",
      "State that participants are compensated",
      "Do not describe it as a treatment"
    ],
    published_ago: 4.days
  },
  {
    org: "Atlas Type",
    name: "Atlas Type foundry licences",
    description: "Typeface licences for independent studios. We want design and culture shows.",
    value: 2100.0,
    status: "active",
    genres: [ "Arts & culture", "Business", "Technology" ],
    mediums: [ "Podcast", "Newsletter" ],
    platforms: [ "Substack", "Apple Podcasts" ],
    audience_size: "Under 1k",
    requirements: [ "Mention the indie studio tier", "Name a typeface you like from the catalogue" ],
    published_ago: 21.days
  }
]

others.each do |row|
  org = Organization.find_or_create_by!(name: row[:org])
  campaign!(**row.except(:org).merge(org: org))
end

# --- A couple of content rows, so the Content model is not orphaned -----------

first_active = Campaign.marketplace.first
if first_active
  Content.find_or_initialize_by(title: "Episode 142 — host read", campaigns_id: first_active.id).tap do |c|
    c.date = 5.days.ago
    c.url = nil
    c.save!
  end
end

puts "Seeded #{Organization.count} organizations, #{Campaign.count} campaigns " \
     "(#{Campaign.active.count} active), #{Advertiser.count} advertisers."
