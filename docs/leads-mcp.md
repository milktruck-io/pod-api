# Leads MCP server

Lets admins manage the lead board from the Claude web, desktop and mobile apps. It runs inside `pod-api` at `/mcp`
and uses the same leads as the admin site.

| Tool | What it does |
| --- | --- |
| `find_leads` | Searches or lists leads |
| `add_leads` | Previews a list of leads, such as rows from a spreadsheet, then adds them. Skips duplicates |
| `move_leads` | Moves leads between Outreach, Signed up and Closed |
| `edit_leads` | Changes name, type, niche, contact, email, owner, next step or notes |

Leads can't be removed through Claude. The board doesn't refresh by itself, so reload it to see changes.

## What production serves

Only the admin API, `/mcp` with its sign-in pages, the marketing site's creator application (`POST /api/v1/creators`),
and the `/up` health check. The routes behind the advertiser and
creator frontends have no login yet, so `config/routes.rb` leaves them out of production. Those two frontends need a
login before they can use a deployed `pod-api`.

## Turn it on

1. Host `pod-api` at a public `https` address and run `bin/rails db:migrate`. For Fly.io, follow `docs/deploy.md`.
2. Set `POD_API_PUBLIC_URL` to that address, such as `https://api.example.com`, and restart.
   Until it is set, production has no `/mcp` and no sign-in pages.

## Connect Claude

1. In Claude, add a custom connector with the address `https://api.example.com/mcp`. On a Team or Enterprise plan, an
   owner adds it once and each admin then connects.
2. Sign in with Google or your POD admin password and choose Connect.
3. Attach a spreadsheet and ask, for example, "Add these leads", "Move Garage Theory to signed up" or
   "Change the email for Garage Theory".

Claude Code can't connect: only the Claude apps' return address is allowed.

## Cut off someone's access

Remove them with `bin/rails admins:remove EMAIL=...`. That signs them out of the admin site and Claude at once. Resetting
their password isn't enough, because they could still sign in with Google.

## How sign-in works

Doorkeeper issues the tokens (`config/initializers/doorkeeper.rb`). They work only on `/mcp`, last an hour, renew
themselves and are stored hashed. The pages are in `app/controllers/connect`.
