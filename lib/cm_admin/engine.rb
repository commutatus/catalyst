require 'rails'
require 'importmap-rails'
require 'fugit'
require 'lexxy'
require 'rswag/ui'
require 'flightdeck'
require_relative 'cm_mcp'

module Contracts
end

module Blueprints
end

module CmAdmin
  class Engine < Rails::Engine
    isolate_namespace CmAdmin

    paths.add 'app/contracts', eager_load: true
    paths.add 'app/blueprints', eager_load: true

    initializer 'cm_admin.beta_version_check' do
      if Rails.env.production? && CmAdmin::VERSION.include?('beta')
        raise "CmAdmin: beta version (#{CmAdmin::VERSION}) is not allowed in #{Rails.env} environment."
      end
    end

    initializer 'cm_admin.api_docs_routes' do |app|
      app.routes.prepend do
        get '/api-docs/v1/swagger.yaml', to: 'cm_api/api_docs#swagger_v1'

        mount Rswag::Ui::Engine => '/api-docs'
        mount Flightdeck::Engine => '/jobs' if defined?(SolidQueue)
      end
    end

    initializer 'cm_admin.flightdeck' do
      next unless defined?(SolidQueue)

      Flightdeck.configure do |config|
        config.base_controller_class = 'CmAdmin::ApplicationController'
      end
    end

    initializer 'cm_admin.rswag_ui' do
      Rswag::Ui.configure do |c|
        c.swagger_endpoint '/api-docs/v1/swagger.yaml', 'API V1 Docs'
      end
    end

    initializer 'cm_admin.zeitwerk_cm_api', before: :set_autoload_paths do |app|
      contracts_path = root.join('app/contracts')
      blueprints_path = root.join('app/blueprints')

      Rails.autoloaders.main.push_dir(contracts_path, namespace: ::Contracts)
      Rails.autoloaders.main.push_dir(blueprints_path, namespace: ::Blueprints)

      app.config.eager_load_paths << contracts_path
      app.config.eager_load_paths << blueprints_path
    end

    initializer 'cm_admin.dry_validation_macros' do
      require 'dry/validation'

      Dir[root.join('app/contracts/cm_api/macros/**/*.rb')].each do |macro_file|
        require macro_file
      end
    end

    initializer 'RailsAdmin precompile hook', group: :all do |app|
      app.config.assets.precompile += %w[
        cm_admin/cm_admin.css
        cm_admin/cm_session.css
        cm_admin/custom.js
        cm_admin/custom.css
      ]
    end

    initializer 'field_error_proc' do |_app|
      ActionView::Base.field_error_proc = proc do |html_tag, _instance|
        html_tag.html_safe
      end
    end

    def mount_path
      CmAdmin::Engine.routes.find_script_name({})
    end

    initializer 'cm_admin.importmap', before: 'importmap' do |app|
      # NOTE: this will add pins from this engine to the main app
      # https://github.com/rails/importmap-rails#composing-import-maps
      app.config.importmap.paths << root.join('config/importmap.rb')

      # NOTE: something about cache; I did not look into it.
      # https://github.com/rails/importmap-rails#sweeping-the-cache-in-development-and-test
      app.config.importmap.cache_sweepers << root.join('app/assets/javascripts')
      app.config.importmap.cache_sweepers << root.join('vendor/javascript')
    end

    # NOTE: add engine manifest to precompile assets in production
    initializer 'cm_admin.assets' do |app|
      app.config.assets.paths << root.join('app/assets/builds')
      app.config.assets.paths << root.join('vendor/javascript')
      app.config.assets.paths << Lexxy::Engine.root.join("app/assets/stylesheets")
      app.config.assets.precompile += %w[cm_admin_manifest lexxy.js]
    end

    rake_tasks do
      load CmAdmin::Engine.root.join('lib/tasks/cm_admin_css.rake')
    end

    initializer 'cm_admin.action_text' do
      ActiveSupport.on_load(:action_text_content) do
        default_allowed_attributes = Class.new.include(ActionText::ContentHelper).new.sanitizer_allowed_attributes
        extra_allowed_attributes = %w[target controls poster data-language style data-mentioned-id]
        ActionText::ContentHelper.allowed_attributes = default_allowed_attributes + extra_allowed_attributes
      end
    end

    # Check for pending migrations after initialization
    config.after_initialize do
      CmAdmin::MigrationChecker.check_pending_migrations!

      if !ActiveRecord::Base.db_task_running? && ActiveRecord::Base.connection.data_sources.include?('cm_platform_settings') &&
         defined?(::CmPlatformSetting)
        ::CmPlatformSetting.sync_project_settings_to_config
      end

      if !ActiveRecord::Base.db_task_running? && ActiveRecord::Base.connection.data_sources.include?('cm_cron_jobs') &&
         defined?(::CmCronJob)
        if ActiveRecord::Base.connection.column_exists?(:cm_cron_jobs, :next_run_at)
          Rails.logger.info 'Loading CmAdmin cron schedules...'
          ::CmCronJob.active.where(next_run_at: nil).find_each(&:schedule_job)
          Rails.logger.info 'CmAdmin cron schedules loaded successfully.'
        else
          Rails.logger.warn 'CmAdmin: `next_run_at` column missing on cm_cron_jobs. Run `rails g cm_admin:cm_cron_improvements`.'
        end
      end
    end
  end
end
