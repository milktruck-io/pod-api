# Deploy pod-api to Fly.io

Settings are in `fly.toml`. Production serves the admin API and the leads MCP server (`docs/leads-mcp.md`). The
only thing it does without a login is take creator applications from the marketing site.

## First deploy

Needs [flyctl](https://fly.io/docs/flyctl/install/) and access to the team's Fly organization. Run these from a clean
checkout: Bundler on Windows rewrites `Gemfile.lock` for Windows only, and the image then can't build. If
`git status` lists it, run `git restore Gemfile.lock`.

1. Sign in and check what the app already has. `pod-api-gwc3-g` was created on Fly on 2026-12-22, so don't create it
   again. To use a different app, change `app` and `POD_API_PUBLIC_URL` in `fly.toml` together.

   ```
   fly auth login
   fly status --app pod-api-gwc3-g
   fly secrets list --app pod-api-gwc3-g
   ```

2. Skip this if the secrets already list `DATABASE_URL`. Create the database and attach it, which sets `DATABASE_URL`.
   `create` prints the cluster id. The Developer plan is the smallest and keeps backups for one day.

   ```
   fly mpg create --name pod-api-db --org <org> --region iad --plan dev-256
   fly mpg attach <cluster id> --app pod-api-gwc3-g
   ```

3. Skip this if the secrets already list `SECRET_KEY_BASE`. Set the key that signs cookies. Use PowerShell or
   bash: Command Prompt would set the text of the command as the key. Changing it later signs people out of the page
   that connects Claude.

   ```
   fly secrets set --app pod-api-gwc3-g "SECRET_KEY_BASE=$(ruby -rsecurerandom -e 'puts SecureRandom.hex(64)')"
   ```

4. Deploy. The database is migrated before the new version starts, and a failed migration stops the deploy.
   `--ha=false` starts one machine instead of two.

   ```
   fly deploy --ha=false
   ```

5. Create an admin. It asks for a password of 12 characters or more. Leave it blank if they'll only use Google, which
   needs a Gmail or Google Workspace address (see below).

   ```
   fly ssh console --app pod-api-gwc3-g --pty -C "/rails/bin/rails admins:save EMAIL=you@example.com NAME=You"
   ```

6. Check that `https://pod-api-gwc3-g.fly.dev/up` is green, then follow "Connect Claude" in `docs/leads-mcp.md` with
   `https://pod-api-gwc3-g.fly.dev/mcp`.

Later deploys need only step 4.

## Google sign-in

Only people who are already admins can sign in. The email must match, and be a Gmail or Google Workspace address.

1. In Google Cloud Console, create an OAuth client of type "Web application" with these authorized redirect URIs:

   ```
   https://pod-api-gwc3-g.fly.dev/connect/google_sign_in
   https://pod-main.fly.dev/admin/google/callback
   https://podcollective.app/admin/google/callback
   https://www.podcollective.app/admin/google/callback
   http://localhost:5173/admin/google/callback
   ```

2. If the consent screen is in "Testing", add each admin as a test user, or publish it.
3. Set `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` as secrets on this app, on its Secrets page in the Fly dashboard.
   pod-main doesn't need them.

## Good to know

- To use your own domain, run `fly certs add api.example.com`, change `POD_API_PUBLIC_URL`, deploy, and connect Claude
  again with the new address.
- For pod-main's lead board, set `POD_API_URL` to this app's address on pod-main.
- Uploaded files aren't kept between deploys. Nothing in production uploads files yet.
- `SECRET_KEY_BASE` replaces `RAILS_MASTER_KEY`, which isn't needed: the app reads nothing from its credentials file.
