require "rails"
require "action_cable/engine"
require "commonmarker"
require "devise"
require "importmap-rails"
require "sidekiq"
require "sidekiq-cron"
require "lexxy"
require "rswag/ui"
require "ruby_llm"
require_relative "cm_mcp"
require_relative "webhook_router"
require_relative "components_inflector"

module Contracts
end

module Blueprints
end

module Catalyst
  class Engine < Rails::Engine
    isolate_namespace Catalyst

    # Rake tasks (by prefix) that boot the app without serving admin requests,
    # e.g. so db:migrate can run before the database exists or assets:precompile
    # can run in an image build with no database. `db:seed` is excluded because
    # seeds legitimately need the admin models and routes. catalyst:install_migrations
    # installs the migration that renames the engine's tables, so it runs before they exist.
    EXCLUDED_PROCESSES = %w[db: assets: catalyst:install_migrations].freeze
    GENERATOR_COMMANDS = %w[Rails::Command::GenerateCommand Rails::Command::DestroyCommand].freeze

    # True for processes that never serve a request: db:/assets: rake tasks and
    # `rails generate` / `rails destroy`. In these processes Catalyst must not
    # build Catalyst::Model wrappers or otherwise touch the database.
    def self.excluded_process_running?
      rake_task_excluded? || generator_running?
    end

    def self.rake_task_excluded?
      return false unless defined?(Rake) && Rake.respond_to?(:application)

      Rake.application.top_level_tasks.any? do |task|
        task != "db:seed" && task.start_with?(*EXCLUDED_PROCESSES)
      end
    end

    # `ARGV` is unreliable here: Rails::Command.with_argv strips the command
    # name before boot_application! runs, so `g`/`generate` is already gone by
    # the time to_prepare callbacks fire. The command classes themselves are
    # only loaded in generator/destroy processes, which makes them a reliable
    # signal — unlike `defined?(::Rails::Generators)`, which any gem's eager
    # require of "rails/generators" can trip in a normal server/console.
    def self.generator_running?
      GENERATOR_COMMANDS.any? { |klass| Object.const_defined?(klass) }
    end

    paths.add "app/contracts", eager_load: true
    paths.add "app/blueprints", eager_load: true

    initializer "catalyst.beta_version_check" do
      if Rails.env.production? && Catalyst::VERSION.include?("beta")
        raise "Catalyst: beta version (#{Catalyst::VERSION}) is not allowed in #{Rails.env} environment."
      end
    end

    # Apply the host's Catalyst.configure blocks once every app initializer has run.
    # Must stay above the OTP to_prepare below, which reads the configured flags.
    # Skipped for db:/assets: rake tasks so migrations and asset builds never load
    # app models; generator processes still apply it so generators see the
    # configured flags, while pending model initialization stays skipped there.
    config.to_prepare do
      Catalyst.apply_deferred_configuration! unless Catalyst::Engine.rake_task_excluded?
      if Catalyst.config.mcp_enabled && !Catalyst::Engine.excluded_process_running?
        Catalyst::Mcp::Server.build_tools!
      end
    end

    # Evaluate each model's catalyst block once its file has finished loading,
    # after any enums declared below the Catalyst concern (see Catalyst.defer_model_initialization).
    initializer "catalyst.deferred_model_initialization" do
      Rails.autoloaders.each do |loader|
        loader.on_load { |_cpath, value, _abspath| Catalyst.initialize_pending_model(value) }
      end
    end

    # Register the gem's Devise strategy + model only when the host app
    # has opted in via config.use_catalyst_otp = true. Uses config.to_prepare, whose
    # blocks are registered by Rails' Finisher after every app initializer, so it runs
    # after the host's own to_prepare blocks (where Catalyst.configure sets the flag)
    # but before eager_load!. The autoload lets the User model reference the module
    # before registration; a host's own Devise.add_module overrides it. Host apps that
    # haven't opted in keep using their own Devise strategy/model — the gem doesn't interfere.
    # RubyLLM's railtie writes one-shot usage rows (transcription, embedding, ...) through
    # RubyLLM::ActiveRecord::Usage, which skips RubyLlmUsage's callbacks that roll costs up to the owner.
    config.to_prepare do
      next if Catalyst::Engine.excluded_process_running?

      RubyLLM::Accounting::Usage.ledger = ::Catalyst::RubyLlmUsage
    end

    initializer "catalyst.otp_auth" do
      Devise::Models.autoload(:CatalystAuthenticatable, "devise/models/catalyst_authenticatable")
    end

    config.to_prepare do
      next if Catalyst.config.auth_method == :custom

      next unless Catalyst.config.use_catalyst_otp

      require "devise/strategies/catalyst_authenticatable"
      require "devise/models/catalyst_authenticatable"
      Warden::Strategies.add(:catalyst_authenticatable, Devise::Strategies::CatalystAuthenticatable)
      next if Devise::ALL.include?(:catalyst_authenticatable)

      Devise.add_module(:catalyst_authenticatable, {
        strategy: true,
        controller: :sessions,
        model: "devise/models/catalyst_authenticatable",
        route: :session
      })
    end

    initializer "catalyst.api_docs_routes" do |app|
      app.routes.prepend do
        get "/api-docs/v1/swagger.yaml", to: "cm_api/api_docs#swagger_v1"

        mount Rswag::Ui::Engine => "/api-docs"
      end
    end

    initializer "catalyst.rswag_ui" do
      Rswag::Ui.configure do |c|
        c.openapi_endpoint "/api-docs/v1/swagger.yaml", "API V1 Docs"
      end
    end

    initializer "catalyst.components_inflector", before: :set_autoload_paths do
      loader = Rails.autoloaders.main
      loader.inflector = Catalyst::ComponentsInflector.new(loader.inflector) unless loader.inflector.is_a?(Catalyst::ComponentsInflector)
    end

    initializer "catalyst.zeitwerk_api", before: :set_autoload_paths do |app|
      contracts_path = root.join("app/contracts")
      blueprints_path = root.join("app/blueprints")

      Rails.autoloaders.main.push_dir(contracts_path, namespace: ::Contracts)
      Rails.autoloaders.main.push_dir(blueprints_path, namespace: ::Blueprints)

      eager_load_paths = app.config.eager_load_paths.map(&:to_s)
      [contracts_path, blueprints_path].each do |path|
        app.config.eager_load_paths << path.to_s unless eager_load_paths.include?(path.to_s)
      end
    end

    initializer "catalyst.dry_validation_macros" do
      require "dry/validation"

      Dir[root.join("app/contracts/cm_api/macros/**/*.rb")].each do |macro_file|
        require macro_file
      end
    end

    initializer "RailsAdmin precompile hook", group: :all do |app|
      app.config.assets.precompile += %w[
        catalyst/application.css
        catalyst/cm_session.css
        catalyst/custom.js
        catalyst/custom.css
      ]
    end

    initializer "field_error_proc" do |_app|
      ActionView::Base.field_error_proc = proc do |html_tag, _instance|
        html_tag.html_safe
      end
    end

    def mount_path
      Catalyst::Engine.routes.find_script_name({})
    end

    initializer "catalyst.mcp_oauth_discovery_routes" do |app|
      app.routes.prepend do
        if Catalyst::Mcp::Oauth.enabled?
          get "/.well-known/oauth-authorization-server/*path", to: "catalyst/oauth_metadata#root_authorization_server",
            format: false
          get "/.well-known/oauth-protected-resource/*path", to: "catalyst/oauth_metadata#root_protected_resource",
            format: false
        end
      end
    end

    initializer "catalyst.sidekiq" do |_app|
      Sidekiq.configure_server do |config|
        config.capsule("catalyst") do |cap|
          cap.concurrency = 1
          cap.queues = %w[cm_cron]
        end

        config.on(:startup) do
          Rails.logger.info "Loading Sidekiq schedules..."
          ::Catalyst::CronJob.all.each(&:schedule_job)
          Rails.logger.info "Sidekiq schedules loaded successfully."
        end

        config.on(:shutdown) do
          Rails.logger.info "Shutting down Sidekiq..."
          Sidekiq::Cron::Job.destroy_all!
          Rails.logger.info "Sidekiq shut down successfully."
        end
      end
      Sidekiq::Cron.configure { |config| config.default_namespace = "cm_cron" }
    end

    initializer "catalyst.importmap", before: "importmap" do |app|
      # NOTE: this will add pins from this engine to the main app
      # https://github.com/rails/importmap-rails#composing-import-maps
      app.config.importmap.paths << root.join("config/importmap.rb")

      # NOTE: something about cache; I did not look into it.
      # https://github.com/rails/importmap-rails#sweeping-the-cache-in-development-and-test
      app.config.importmap.cache_sweepers << root.join("app/assets/javascripts")
      app.config.importmap.cache_sweepers << root.join("vendor/javascript")
    end

    # NOTE: add engine manifest to precompile assets in production
    initializer "catalyst.assets" do |app|
      app.config.assets.paths << root.join("app/assets/builds")
      app.config.assets.paths << root.join("vendor/javascript")
      app.config.assets.paths << Lexxy::Engine.root.join("app/assets/stylesheets")
      app.config.assets.precompile += %w[catalyst_manifest lexxy.min.js local-time.es2017-esm.js]
    end

    rake_tasks do
      load Catalyst::Engine.root.join("lib/tasks/catalyst_css.rake")
      load Catalyst::Engine.root.join("lib/tasks/catalyst_deploy_config.rake")
      load Catalyst::Engine.root.join("lib/tasks/catalyst_verify.rake")
      load Catalyst::Engine.root.join("lib/tasks/catalyst_upgrade.rake")
    end

    initializer "catalyst.deprecator" do |app|
      app.deprecators[:catalyst] = Catalyst.deprecator
    end

    initializer "catalyst.action_text" do
      ActiveSupport.on_load(:action_text_content) do
        default_allowed_attributes = Class.new.include(ActionText::ContentHelper).new.sanitizer_allowed_attributes
        extra_allowed_attributes = %w[target controls poster data-language style data-mentioned-id]
        ActionText::ContentHelper.allowed_attributes = default_allowed_attributes + extra_allowed_attributes
      end
    end

    # Check for pending migrations after initialization
    config.after_initialize do
      Catalyst::MigrationChecker.check_pending_migrations!
      Catalyst::ConfigDeploySync.check_config_deploy_sync!
      Catalyst.disallow_deprecations_in_development
      Catalyst::AirbrakeErrorSubscriber.register_if_airbrake_loaded!
    end
  end
end
