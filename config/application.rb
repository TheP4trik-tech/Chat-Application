require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module ChatAppViaRabbitMq
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Only loads a subset of middleware suitable for API only apps.
    # Middleware like session, flash, cookies can be added back manually.
    # Skip views, helpers and assets when generating a new resource.
    config.api_only = true

    # Devise/Warden still writes to the session internally on sign_in/sign_up
    # even though we authenticate via JWT. Without this, API-only mode's
    # missing session middleware raises DisabledSessionError.
    #
    # The ERB desktop frontend (app/controllers/web) logs in with this session too.
    # Cookie store (encrypted with secret_key_base): ERB logins survive a server restart,
    # which the old in-memory CacheStore didn't. The API never reads it: see
    # spec/requests/api/v1/session_cookie_spec.rb.
    config.middleware.use ActionDispatch::Cookies
    config.middleware.use ActionDispatch::Session::CookieStore, key: "_chattero_session"
    # ERB pages only: flash notices after redirects, and _method=delete in forms (logout)
    config.middleware.use ActionDispatch::Flash
    config.middleware.use Rack::MethodOverride

    # Vite dev server runs on a different origin than Rails; ActionCable rejects
    # cross-origin WebSocket handshakes by default, same category of problem CORS
    # already solves for the REST API. localhost:3000 = the ERB pages themselves.
    config.action_cable.allowed_request_origins = [ "http://localhost:5173", "http://localhost:3000" ]

    # Where the root page sends phones (the React app); desktops stay on the ERB pages
    config.x.react_app_url = ENV.fetch("REACT_APP_URL", "http://localhost:5173")

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
