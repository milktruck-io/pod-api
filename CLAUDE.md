# POD

Multi-repo platform. This repo (`pod-api`) is the Rails 8.1 / PostgreSQL JSON API;
the frontends are sibling checkouts under `~/code`:

| Repo | Role | Dev port |
| --- | --- | --- |
| `pod-api` | Rails JSON API (`/api/v1`) | 3000 |
| `pod-advertiser` | Advertiser platform (React Router v8 + TS) | 5173 |
| `pod-creator` | Creator platform (React Router v8 + TS) | 5174 |
| `pod-main` | Marketing site + creator application | 5175 |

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

## Row lists and overflow

The campaign row lists (Manage campaigns, and the marketplace's list view) use
`.pod-rows` in `app.css`. It is deliberately **not** `overflow: hidden`.

`overflow: hidden` is the obvious way to make rows respect a rounded container,
but it also clips each row's action tooltips, which the design system positions
absolutely inside the row. Instead, the first and last rows carry their own
corner radii, so the corners still clip while overflowing children escape.

Two consequences to keep in mind when touching this:

- **The row separator and the row's padding/gap live in CSS, not inline.** An
  inline style would outrank the media query and `:last-child`, so moving them
  back inline would resurrect both the doubled bottom border and the narrow-width
  overflow.
- **The design system's `Tooltip` stays mounted at `opacity: 0`** rather than
  unmounting. Absolutely-positioned elements still count toward the scroll area,
  so near the right edge they widen the page even while invisible. That is why
  `.pod-row-actions [role="tooltip"]` is `display: none` below 700px, and why the
  status chip hides below 760px — together they keep the page from ever scrolling
  sideways, which was verified from 320px to 1600px.

`Tooltip` also sets `pointer-events: none`, so `elementFromPoint` never returns it
— don't try to assert it is "on top" that way. A hover/no-hover screenshot diff
over the strip above the list is the reliable check (98.8% of those pixels repaint
with the fix, 0% with `overflow: hidden`).

### Styled tooltip, not two tooltips

`IconButton` sets `title={label}`, which is right for an icon-only button standing
on its own but means a **wrapped** one shows the browser's native tooltip next to
the styled one. Use **`shared/RowAction`** wherever an icon button needs a styled
tooltip: it pairs `Tooltip` + `IconButton` and suppresses the native title.

It works without editing `app/ds/` because `IconButton` spreads `{...rest}` last,
so a later `title` wins, and in React `title: undefined` means "do not render the
attribute". A cast is needed only because `title` is not one of `IconButton`'s
declared props. If this pattern spreads, the better fix is to give the design
system's `IconButton` a `title` passthrough upstream and re-sync.

`RowAction` takes both `label` (row-specific, for screen readers — "Delete Studio
Sessions winter tour") and `tip` (short, for the visible tooltip — "Delete
campaign"). Icon buttons with **no** styled tooltip should keep their native title:
the theme toggle, marketplace refresh, filter toggle and the wizard's asset
controls all rely on it as their only hint.

## Budget dial

`BudgetDial` draws its arc in a fixed viewBox, and **SVG clips anything outside
it** — there is no overflow to spill into. The min/max labels sit at
`LABEL_BASELINE` (`CY + 26`), so `VB_H` has to leave room below that; at 200 the
bottom of those labels was cut off. Pointer maths derives the centre from
`CY / VB_H`, so changing `VB_H` is safe — nothing else needs touching.

The axis labels are **derived from `MIN`/`MAX`** via `axisLabel()`, not written
out. Raising the ceiling to `100_000` previously left the right-hand label still
reading `$25k`, claiming a range the dial no longer had. Keep them derived.

## Marketplace filters: column or drawer

At 901px and up the filter panel is a sticky column beside the results. At 900px
and below it becomes a left drawer opened by a floating button at the bottom left,
because a 300px column leaves room for only one card per row at that width.

The breakpoint is **CSS, not a JS media query** (`.pod-market*` in `app.css`), and
the panel is rendered unconditionally in one place — only its box changes. Two
reasons that matters:

- Server-rendered markup is already correct, so a phone never flashes a sidebar it
  is about to collapse.
- There is exactly one instance of the filter state. Rendering the panel twice
  (once inline, once in a drawer) would be the obvious approach and would split it.

Because the breakpoint is CSS, a drawer left open while resizing to desktop can't
leak: the scrim and the floating button are `display: none` above the breakpoint,
so no resize listener is needed to reconcile them.

Three gotchas baked into that CSS:

- The closed drawer uses `visibility: hidden`, not just `transform`, so it is out
  of the tab order and the accessibility tree.
- `align-self: start` — needed for the sticky desktop column — **also applies to
  an absolutely-positioned box**, where it makes the drawer shrink to its content
  height instead of stretching between `top: 0` and `bottom: 0`. It overflowed a
  short viewport until the drawer rule set `align-self: stretch`.
- Inline styles would outrank these media queries, which is why the panel's box
  styling lives in `app.css` rather than on the `<aside>`.

Escape and a scrim click both close it, and the page behind gets `.pod-no-scroll`
while it is open. The floating button carries a count of active filters.

## Icon-only controls

`shared/IconSegmentedControl` is the icon counterpart to the design system's
`SegmentedControl`, which types its option `label` as a string and renders it as
text. Same reason as `WizardSteps`: the behaviour we need isn't in the vendored
component's declared props, so the variant lives in `shared/` and mirrors the
original's chrome token for token (pill track on `--surface-sunken`, 4px inset,
36px buttons, `--ink-900` fill on the selected one).

The marketplace view toggle uses it with the conventional pair — `layout-grid`
(four blocks) and `list` (dots with lines). Keep `SegmentedControl` where the
options genuinely read as words, like the wizard's Publish / Keep as draft.

Icon-only buttons need an `aria-label`, and here a native `title` is the *wanted*
hint rather than a duplicate, because there is no styled `Tooltip` in play — the
opposite of `RowAction`. See the tooltip rules under "Row lists and overflow".

A silent failure mode worth knowing: `Icon` renders through a CSS `mask` pointing
at `unpkg.com/lucide-static@0.460.0/icons/<name>.svg`. A wrong or missing name
does not error — the element just paints nothing. Check the name resolves before
relying on it.

## Campaign visibility

A campaign's `status` *is* its marketplace visibility, since `Campaign.marketplace`
is `status: active`:

| status | meaning |
| --- | --- |
| `active` | listed on the creator marketplace |
| `paused` | published once, since withdrawn |
| `draft` | never published |

`isListed()` and `nextVisibility()` in `app/shared/format.ts` own that mapping —
use them instead of scattering `=== "active"` checks. Toggling flips
`active ↔ paused`; a draft publishes to `active`.

**`published_at` is never cleared**, so pausing and republishing keeps the original
listing date and a returning campaign doesn't resurface as new. The API only
stamps it when it is still null.

Pausing removes a campaign from the marketplace but **not** from the advertiser's
manage list — that view is scoped by organization, not status, and there is a test
pinning that.

### Confirmation is required

Every consequential row action goes through `shared/ConfirmDialog`, never a single
click and never a browser `confirm()` (a native dialog blocks the page and breaks
automation). The copy spells out the *consequence*, not just "are you sure":
pulling a campaign down says creators mid-application lose access and that nothing
is deleted; publishing says any creator in the network can then apply.

If you add another destructive or outward-facing row action, put it on
`ConfirmDialog` too rather than writing a fresh dialog.

## Wizard steps are clickable

`shared/WizardSteps.tsx` is the interactive stepper both wizards use. It is a
**separate component from the design system's `ProgressSteps`**, which is purely
presentational (declared props: `steps`, `current`, `style`) and lives in the
vendored `app/ds/` we don't hand-edit. `WizardSteps` mirrors its visual language
token for token and adds buttons, disabled states and `aria-current`. If this
ever belongs in the design system, add it upstream in Claude Design and re-sync —
don't edit `app/ds/ProgressSteps.tsx` in place.

How far a user may jump is derived, not tracked:

- Each wizard defines `stepIncomplete(index)` as a **pure function of its draft**.
  That one function answers both "can Continue?" and "how far may the stepper
  jump?", so the two can never disagree.
- `maxReachable` is the first incomplete step, folded with `current`
  (`Math.max(firstIncomplete, step)`) so that clearing an earlier field while
  standing further along re-locks the steps ahead without trapping you on a step
  the stepper considers unreachable.
- Steps past `maxReachable` are `disabled` with a title saying which step to
  finish first. Editing an existing campaign unlocks everything immediately,
  since a saved campaign is complete by definition — that is the main win.
- Only steps with required input gate. Budget, Requirements and Assets all have
  workable defaults, so they never block.

Wizard state lives entirely in one `draft` object and the steps are pure views of
it, which is what makes jumping safe. Keep it that way.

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

## The creator application

The marketing site's "Apply as a creator" form is the one write `pod-main`
makes. A completed application **is** a creator row — there is no separate
applications table, and no password, since creator login doesn't exist yet:

- `POST /api/v1/creators` takes `name`, `email`, `channel_name`, `platform`,
  `audience_size`, `genre` and `pitch`. Only name and a well-formed, unused
  email are required; the rest of the form is optional.
- `Creator` therefore uses **`has_secure_password validations: false`** — the
  default presence check on `password_digest` would reject every application.
  `authenticate` still works once a password is set.
- `audience_size` is free text here ("25,000"), unlike `Campaign::AUDIENCE_SIZES`,
  because the form asks creators for a number rather than a bucket.
- `Creator::PLATFORMS` and `Creator::NICHES` are the form's option lists and are
  served from `/api/v1/metadata` alongside the campaign vocabulary. Nothing
  validates inclusion: an application is a public form, so an unanticipated
  answer is stored rather than turned away. `pod-main` keeps its own copy of the
  lists in `app/lib/application.ts` so the page renders with the API down —
  add an option in both places.

Unlike the other two frontends, **pod-main calls the API from its own server**
(a React Router `action`, via `app/lib/api.server.ts`), not from the browser.
CORS only allows the Vite dev origins, so a deployed pod-main could not reach
the API from a browser at all. Set `POD_API_URL` in pod-main's environment;
it defaults to `http://localhost:3000`.

## Conventions

- `campaigns.organizations_id` is the real column name (scaffolded with
  `t.references :organizations`), so `Campaign belongs_to :organization` sets
  `foreign_key: :organizations_id`. Same for `contents.campaigns_id`.
- API responses are snake_case; the TS types in `app/shared/types.ts` mirror them
  exactly, with no case transformation layer.
- Campaign vocabulary (genres, mediums, platforms, audience sizes) lives in
  constants on `Campaign` and is served by `/api/v1/metadata`, so the two frontends
  can never drift apart on wording. Add new options there, not in the frontends.
- The advertiser and creator platforms have **no auth in this build phase.** The
  advertiser platform asks `/api/v1/metadata` which organization it stands in for.
  Their routes exist only in development and test (`config/routes.rb`); give them a
  login before serving them in production.

## Commands

```bash
bin/rails db:prepare      # migrate + seed
bin/rails server          # :3000
bin/rails test

# in each frontend
npm run dev -- --port 5173
npm run typecheck && npm run lint && npm run build
```
