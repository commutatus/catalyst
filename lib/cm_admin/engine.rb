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

module CmAdmin
  class Engine < Rails::Engine
    isolate_namespace CmAdmin

    # Rake tasks (by prefix) that boot the app without serving admin requests,
    # e.g. so db:migrate can run before the database exists or assets:precompile
    # can run in an image build with no database. `db:seed` is excluded because
    # seeds legitimately need the admin models and routes.
    EXCLUDED_PROCESSES = %w[db: assets:].freeze
    GENERATOR_COMMANDS = %w[Rails::Command::GenerateCommand Rails::Command::DestroyCommand].freeze

    # True for processes that never serve a request: db:/assets: rake tasks and
    # `rails generate` / `rails destroy`. In these processes cm-admin must not
    # build CmAdmin::Model wrappers or otherwise touch the database.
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
    # TODO: Remove this workaround once the Gehna application removes coffee-rails.
    # Ref PR: https://github.com/commutatus/cm-admin/pull/1952
    def self.generator_running?
      GENERATOR_COMMANDS.any? { |klass| Object.const_defined?(klass) }
    end

    paths.add "app/contracts", eager_load: true
    paths.add "app/blueprints", eager_load: true

    initializer "cm_admin.beta_version_check" do
      if Rails.env.production? && CmAdmin::VERSION.include?("beta")
        raise "CmAdmin: beta version (#{CmAdmin::VERSION}) is not allowed in #{Rails.env} environment."
      end
    end

    # Apply the host's CmAdmin.configure blocks once every app initializer has run.
    # Must stay above the OTP to_prepare below, which reads the configured flags.
    # Skipped for db:/assets: rake tasks so migrations and asset builds never load
    # app models; generator processes still apply it so generators see the
    # configured flags, while pending model initialization stays skipped there.
    config.to_prepare do
      CmAdmin.apply_deferred_configuration! unless CmAdmin::Engine.rake_task_excluded?
      if CmAdmin.config.mcp_enabled && !CmAdmin::Engine.excluded_process_running?
        CmAdmin::Mcp::Server.build_tools!
      end
    end

    # Evaluate each model's cm_admin block once its file has finished loading,
    # after any enums declared below the CmAdmin concern (see CmAdmin.defer_model_initialization).
    initializer "cm_admin.deferred_model_initialization" do
      Rails.autoloaders.each do |loader|
        loader.on_load { |_cpath, value, _abspath| CmAdmin.initialize_pending_model(value) }
      end
    end

    # Register the gem's Devise strategy + model only when the host app
    # has opted in via config.use_catalyst_otp = true. Uses config.to_prepare, whose
    # blocks are registered by Rails' Finisher after every app initializer, so it runs
    # after the host's own to_prepare blocks (where CmAdmin.configure sets the flag)
    # but before eager_load!. The autoload lets the User model reference the module
    # before registration; a host's own Devise.add_module overrides it. Host apps that
    # haven't opted in keep using their own Devise strategy/model — the gem doesn't interfere.
    # RubyLLM's railtie writes one-shot usage rows (transcription, embedding, ...) through
    # RubyLLM::ActiveRecord::Usage, which skips RubyLlmUsage's callbacks that roll costs up to the owner.
    config.to_prepare do
      next if CmAdmin::Engine.excluded_process_running?

      RubyLLM::Accounting::Usage.ledger = ::RubyLlmUsage
    end

    initializer "cm_admin.otp_auth" do
      Devise::Models.autoload(:CmAdminAuthenticatable, "devise/models/cm_admin_authenticatable")
    end

    config.to_prepare do
      next if CmAdmin.config.auth_method == :custom

      next unless CmAdmin.config.use_catalyst_otp

      require "devise/strategies/cm_admin_authenticatable"
      require "devise/models/cm_admin_authenticatable"
      Warden::Strategies.add(:cm_admin_authenticatable, Devise::Strategies::CmAdminAuthenticatable)
      next if Devise::ALL.include?(:cm_admin_authenticatable)

      Devise.add_module(:cm_admin_authenticatable, {
        strategy: true,
        controller: :sessions,
        model: "devise/models/cm_admin_authenticatable",
        route: :session
      })
    end

    initializer "cm_admin.api_docs_routes" do |app|
      app.routes.prepend do
        get "/api-docs/v1/swagger.yaml", to: "cm_api/api_docs#swagger_v1"

        mount Rswag::Ui::Engine => "/api-docs"
      end
    end

    initializer "cm_admin.rswag_ui" do
      Rswag::Ui.configure do |c|
        c.openapi_endpoint "/api-docs/v1/swagger.yaml", "API V1 Docs"
      end
    end

    initializer "cm_admin.components_inflector", before: :set_autoload_paths do
      loader = Rails.autoloaders.main
      loader.inflector = CmAdmin::ComponentsInflector.new(loader.inflector) unless loader.inflector.is_a?(CmAdmin::ComponentsInflector)
    end

    initializer "cm_admin.zeitwerk_cm_api", before: :set_autoload_paths do |app|
      contracts_path = root.join("app/contracts")
      blueprints_path = root.join("app/blueprints")

      Rails.autoloaders.main.push_dir(contracts_path, namespace: ::Contracts)
      Rails.autoloaders.main.push_dir(blueprints_path, namespace: ::Blueprints)

      eager_load_paths = app.config.eager_load_paths.map(&:to_s)
      [contracts_path, blueprints_path].each do |path|
        app.config.eager_load_paths << path.to_s unless eager_load_paths.include?(path.to_s)
      end
    end

    initializer "cm_admin.dry_validation_macros" do
      require "dry/validation"

      Dir[root.join("app/contracts/cm_api/macros/**/*.rb")].each do |macro_file|
        require macro_file
      end
    end

    initializer "RailsAdmin precompile hook", group: :all do |app|
      app.config.assets.precompile += %w[
        cm_admin/cm_admin.css
        cm_admin/cm_session.css
        cm_admin/custom.js
        cm_admin/custom.css
      ]
    end

    initializer "field_error_proc" do |_app|
      ActionView::Base.field_error_proc = proc do |html_tag, _instance|
        html_tag.html_safe
      end
    end

    def mount_path
      CmAdmin::Engine.routes.find_script_name({})
    end

    initializer "cm_admin.mcp_oauth_discovery_routes" do |app|
      app.routes.prepend do
        if CmAdmin::Mcp::Oauth.enabled?
          get "/.well-known/oauth-authorization-server/*path", to: "cm_admin/oauth_metadata#root_authorization_server",
            format: false
          get "/.well-known/oauth-protected-resource/*path", to: "cm_admin/oauth_metadata#root_protected_resource",
            format: false
        end
      end
    end

    initializer "cm_admin.sidekiq" do |_app|
      Sidekiq.configure_server do |config|
        config.capsule("cm_admin") do |cap|
          cap.concurrency = 1
          cap.queues = %w[cm_cron]
        end

        config.on(:startup) do
          Rails.logger.info "Loading Sidekiq schedules..."
          ::CmCronJob.all.each(&:schedule_job)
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

    initializer "cm_admin.importmap", before: "importmap" do |app|
      # NOTE: this will add pins from this engine to the main app
      # https://github.com/rails/importmap-rails#composing-import-maps
      app.config.importmap.paths << root.join("config/importmap.rb")

      # NOTE: something about cache; I did not look into it.
      # https://github.com/rails/importmap-rails#sweeping-the-cache-in-development-and-test
      app.config.importmap.cache_sweepers << root.join("app/assets/javascripts")
      app.config.importmap.cache_sweepers << root.join("vendor/javascript")
    end

    # NOTE: add engine manifest to precompile assets in production
    initializer "cm_admin.assets" do |app|
      app.config.assets.paths << root.join("app/assets/builds")
      app.config.assets.paths << root.join("vendor/javascript")
      app.config.assets.paths << Lexxy::Engine.root.join("app/assets/stylesheets")
      app.config.assets.precompile += %w[cm_admin_manifest lexxy.min.js local-time.es2017-esm.js]
    end

    rake_tasks do
      load CmAdmin::Engine.root.join("lib/tasks/cm_admin_css.rake")
      load CmAdmin::Engine.root.join("lib/tasks/cm_admin_deploy_config.rake")
      load CmAdmin::Engine.root.join("lib/tasks/cm_admin_verify.rake")
    end

    initializer "cm_admin.deprecator" do |app|
      app.deprecators[:cm_admin] = CmAdmin.deprecator
    end

    initializer "cm_admin.action_text" do
      ActiveSupport.on_load(:action_text_content) do
        default_allowed_attributes = Class.new.include(ActionText::ContentHelper).new.sanitizer_allowed_attributes
        extra_allowed_attributes = %w[target controls poster data-language style data-mentioned-id]
        ActionText::ContentHelper.allowed_attributes = default_allowed_attributes + extra_allowed_attributes
      end
    end

    # Check for pending migrations after initialization
    config.after_initialize do
      CmAdmin::MigrationChecker.check_pending_migrations!
      CmAdmin::ConfigDeploySync.check_config_deploy_sync!
      CmAdmin.disallow_deprecations_in_development
      CmAdmin::AirbrakeErrorSubscriber.register_if_airbrake_loaded!
    end
  end
end
