# POD

Multi-repo platform. This repo (`pod-api`) is the Rails 8.1 / PostgreSQL JSON API;
the frontends are sibling checkouts under `~/code`:

| Repo | Role | Dev port |
| --- | --- | --- |
| `pod-api` | Rails JSON API (`/api/v1`) | 3000 |
| `pod-advertiser` | Advertiser platform (React Router v8 + TS) | 5173 |
| `pod-creator` | Creator platform (React Router v8 + TS) | 5174 |
| `pod-main` | Marketing site shell (design system only so far) | 5175 |

`architectureDesign.md` holds the current build-phase spec. Read it before adding
frontend surfaces.

## Cross-platform component rule

**Before creating a React component, check whether a similar or near-identical one
already exists — and if it renders a shared domain object, put it in `app/shared/`
rather than in one platform.**

The advertiser and creator platforms describe the *same* campaigns, so they must
render them with the same components. `app/shared/` is kept byte-identical between
`pod-advertiser` and `pod-creator`: change it in one, copy it to the other. Today
that covers the API client, the campaign types and formatters, `CampaignRow`,
`CampaignCard`, `CampaignArtwork`, `StatusBadge`, `TopBar`, `TagPicker`,
`WizardShell` and `StepHeading`.

`WizardShell` is the clearest case: campaign *creation* (advertiser) and campaign
*application* (creator) are different flows that must feel like one product, so both
are built on the same shell. New guided flows go on it too.

## Design system

`app/ds/` in each frontend is a vendored copy of the Claude Design project
**POD Design System** (`claude.ai/design/p/399bad8a-d895-445d-88ee-2dfc317006f6`).

- **Do not hand-edit `app/ds/`.** Change it upstream in Claude Design, then re-sync
  all three repos so they stay identical.
- Import from the barrel only: `import { Button, Card } from "~/ds"`.
- Never hardcode a colour, font or spacing value — use the CSS custom properties
  (`var(--sunset-500)`, `var(--space-5)`, `var(--font-display)`).
- Brand constraints the components don't enforce are listed in `app/ds/README.md`:
  warm black + bone carry ~90% of a screen, sunset orange is the single accent
  (one conversion moment per view), shadows are almost absent, and the `Spray`
  motif is the only gradient — one per section, bleeding off an edge.
- Voice: quiet confidence, short declarative sentences, sentence case, plain status
  words. No emoji, no exclamation marks.

## Campaign artwork and the marketplace cover

`campaign.asset_urls` is ordered, and **the first entry is the marketplace cover** —
the image creators see on the campaign card. There is deliberately no separate
`cover_url` column: choosing a cover in the wizard's Assets step reorders the array,
so there is exactly one source of truth.

- `coverUrl(campaign)` in `app/shared/format.ts` is the only place that reads it.
  `withCover(urls, url)` is the only place that sets it. Use them — don't index
  `asset_urls[0]` by hand.
- `CampaignArtwork` renders the cover when there is one and falls back to a
  deterministic spray plate when there isn't. A cover URL that fails to load also
  falls back, since these URLs are pasted by hand.
- The Assets step renders attached images as a `radiogroup`; clicking one promotes
  it to cover. The Review step shows the chosen cover so it is confirmable before
  publishing.
- **Dropped files are uploaded for real.** `POST /api/v1/uploads` (multipart,
  field `file`) stores the image with Active Storage and returns an absolute URL,
  which the wizard appends to `asset_urls`. So an uploaded file and a pasted link
  have one representation downstream and either can be the cover — nothing below
  the upload needs to know where an image came from.
- Uploads are standalone `ActiveStorage::Blob`s, not attachments: `asset_urls`
  already records which images a campaign uses, and an attachment association
  would duplicate that without owning the ordering that decides the cover. The
  trade-off is orphans, swept by **`bin/rails uploads:purge_orphans`**.
- Limits: 10 MB, and the accepted types are in `UploadsController::ACCEPTED`.
  HEIC/HEIF/TIFF are stored but flagged `web_renderable: false` — there is no
  libvips or ImageMagick on this machine, so they cannot be transcoded and Chrome
  will not display them. The wizard shows a "No preview" tile and warns if one of
  those is picked as the cover.
- Blobs live in `storage/` in development, which is gitignored.
- The advertiser list refreshes itself after a save. The creator marketplace is a
  separate app on its own origin, so it picks up changes on next load or via its
  "Check for new campaigns" button — there is no shared realtime channel.

## Dark mode

`app/theme/` (identical in all three frontends) owns the `data-theme` attribute
that the design system's `tokens/theme-dark.css` keys on.

- `useTheme()` reads the current theme; `setTheme()` / `clearTheme()` change it.
  State is read off the DOM attribute via `useSyncExternalStore`, so there is one
  source of truth and no hydration mismatch.
- `THEME_INIT_SCRIPT` runs inline in `<head>` (see each `root.tsx`) and sets the
  attribute before first paint — without it the page flashes the light palette.
- Default is the viewer's OS preference; an explicit choice is persisted to
  `localStorage` under `pod-theme` and from then on wins over the OS.
- `<ThemeToggle />` is the control. It lives in `shared/TopBar.tsx`, so both
  platforms get it in the same place automatically.
- **Use `<ThemedSpray>` rather than the design system's `Spray` directly.** The
  brand rule is that on warm black the motif switches to a `screen` blend and
  drops the paper grain; `ThemedSpray` applies that from the current theme.

When adding a surface, check it in both themes. The trap is the base ramps
*flip*: `--bone-100` and `--ink-900` swap meaning, so `color: var(--bone-100)` on
`var(--surface-inverse)` is readable in light and invisible in dark. For content
on an inverse surface use `--text-inverse`; for content on a normal surface use
`--text-primary`.

## Conventions

- `campaigns.organizations_id` is the real column name (scaffolded with
  `t.references :organizations`), so `Campaign belongs_to :organization` sets
  `foreign_key: :organizations_id`. Same for `contents.campaigns_id`.
- API responses are snake_case; the TS types in `app/shared/types.ts` mirror them
  exactly, with no case transformation layer.
- Campaign vocabulary (genres, mediums, platforms, audience sizes) lives in
  constants on `Campaign` and is served by `/api/v1/metadata`, so the two frontends
  can never drift apart on wording. Add new options there, not in the frontends.
- There is **no auth in this build phase.** The advertiser platform asks
  `/api/v1/metadata` which organization it stands in for.

## Commands

```bash
bin/rails db:prepare      # migrate + seed
bin/rails server          # :3000
bin/rails test

# in each frontend
npm run dev -- --port 5173
npm run typecheck && npm run lint && npm run build
```
