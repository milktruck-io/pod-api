# Deploy pod-api to Fly.io

Settings are in `fly.toml`. Production serves the admin API and the leads MCP server (`docs/leads-mcp.md`), and nothing
without a login.

## First deploy

Needs [flyctl](https://fly.io/docs/flyctl/install/) and access to the team's Fly organization. Run these from a clean
checkout: Bundler on Windows rewrites `Gemfile.lock` for Windows only, and the image then can't build. If
`git status` lists it, run `git restore Gemfile.lock`.

1. Create the app. Names are shared by everyone on Fly, so if `pod-leads-api` is taken, change `app` and
   `POD_API_PUBLIC_URL` in `fly.toml` together.

   ```
   fly auth login
   fly orgs list
   fly apps create pod-leads-api --org <org>
   ```

2. Create the database and attach it, which sets `DATABASE_URL`. `create` prints the cluster id. The Developer plan is
   the smallest and keeps backups for one day.

   ```
   fly mpg create --name pod-api-db --org <org> --region iad --plan dev-256
   fly mpg attach <cluster id> --app pod-leads-api
   ```

3. Set the key that signs cookies. Use PowerShell or bash: Command Prompt would set the text of the command as the key.
   Changing it later signs people out of the page that connects Claude.

   ```
   fly secrets set --app pod-leads-api "SECRET_KEY_BASE=$(ruby -rsecurerandom -e 'puts SecureRandom.hex(64)')"
   ```

4. Deploy. The database is migrated before the new version starts, and a failed migration stops the deploy.
   `--ha=false` starts one machine instead of two.

   ```
   fly deploy --ha=false
   ```

5. Create an admin. It asks for a password of 12 characters or more.

   ```
   fly ssh console --app pod-leads-api --pty -C "/rails/bin/rails admins:save EMAIL=you@example.com NAME=You"
   ```

6. Check that `https://pod-leads-api.fly.dev/up` is green, then follow "Connect Claude" in `docs/leads-mcp.md` with
   `https://pod-leads-api.fly.dev/mcp`.

Later deploys need only step 4.

## Good to know

- To use your own domain, run `fly certs add api.example.com`, change `POD_API_PUBLIC_URL`, deploy, and connect Claude
  again with the new address.
- For pod-main's lead board, set `POD_API_URL` to this app's address on pod-main.
- Uploaded files aren't kept between deploys. Nothing in production uploads files yet.
- `SECRET_KEY_BASE` replaces `RAILS_MASTER_KEY`, which isn't needed: the app reads nothing from its credentials file.
