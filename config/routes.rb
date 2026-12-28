Rails.application.routes.draw do
  # The admin API, used by pod-main. Everything but signing in needs an admin session.
  namespace :api do
    namespace :v1 do
      namespace :admin do
        resource :session, only: %i[show create destroy]
        resource :google_sign_in, only: %i[new create]
        resource :profile, only: %i[update]
        resources :leads, only: %i[index show create update destroy] do
          member do
            post :restore
            post :revert
          end
        end
      end
    end
  end

  # The leads MCP server and the sign-in that protects it. See docs/leads-mcp.md.
  if LeadsMcp.enabled?
    mount ->(env) { LeadsMcp.call(env) } => "/mcp", as: :leads_mcp

    use_doorkeeper { skip_controllers :applications, :authorized_applications, :token_info }
    post "oauth/register", to: "connect/clients#create"
    get ".well-known/oauth-protected-resource(/mcp)", to: "connect/clients#resource", format: false
    get ".well-known/oauth-authorization-server", to: "connect/clients#server", format: false

    namespace :connect do
      resource :sign_in, only: %i[show create destroy]
      resource :google_sign_in, only: %i[new show]
    end
  end

  # The marketing site's creator application, sent by pod-main's server. Completing
  # it creates a creator. Public on purpose: it can only add, never read.
  namespace :api do
    namespace :v1 do
      resources :creators, only: %i[create]
    end
  end

  # These have no login, so they exist only in development and test. Add a login
  # before moving any of them out of this block.
  if Rails.env.local?
    # JSON API consumed by the pod-advertiser and pod-creator React frontends.
    namespace :api do
      namespace :v1 do
        resources :campaigns, only: %i[index show create update destroy]
        # Multipart image upload for the campaign wizard's Assets step.
        resources :uploads, only: %i[create]
        resources :organizations, only: %i[index]
        resource :metadata, only: %i[show]
      end
    end

    # Scaffolded HTML resources. Kept for local inspection; the frontends use /api/v1.
    resources :advertisers
    resources :creators
    resources :contents
    resources :organizations
    resources :campaigns
  end

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
