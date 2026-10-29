# The React frontends run on their own Vite dev servers, so the JSON API has to
# opt in to cross-origin requests. Development only — production origins get
# added here when the apps are actually deployed.
if Rails.env.development? || Rails.env.test?
  Rails.application.config.middleware.insert_before 0, Rack::Cors do
    allow do
      origins "http://localhost:5173", "http://localhost:5174", "http://localhost:5175",
              "http://127.0.0.1:5173", "http://127.0.0.1:5174", "http://127.0.0.1:5175"

      resource "/api/*",
               headers: :any,
               methods: %i[get post patch put delete options head]
    end
  end
end
