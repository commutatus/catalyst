require 'rails'
require 'importmap-rails'
require 'sidekiq'
require 'sidekiq-cron'
require 'lexxy'
require 'rswag/ui'

module Contracts
end

module Blueprints
end

module CmAdmin
  class Engine < Rails::Engine
    isolate_namespace CmAdmin

    paths.add 'app/contracts', eager_load: true
    paths.add 'app/blueprints', eager_load: true

    initializer 'cm_admin.api_docs_routes' do |app|
      app.routes.prepend do
        get '/api-docs/v1/swagger.yaml', to: 'cm_api/api_docs#swagger_v1'

        mount Rswag::Ui::Engine => '/api-docs'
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

    initializer 'field_error_proc' do |_app|
      ActionView::Base.field_error_proc = proc do |html_tag, _instance|
        html_tag.html_safe
      end
    end

    def mount_path
      CmAdmin::Engine.routes.find_script_name({})
    end

    initializer 'cm_admin.sidekiq' do |_app|
      Sidekiq.configure_server do |config|
        config.capsule("cm_admin") do |cap|
          cap.concurrency = 1
          cap.queues = %w[cm_cron]
        end

        config.on(:startup) do
          Rails.logger.info 'Loading Sidekiq schedules...'
          ::CmCronJob.all.each(&:schedule_job)
          Rails.logger.info 'Sidekiq schedules loaded successfully.'
        end

        config.on(:shutdown) do
          Rails.logger.info 'Shutting down Sidekiq...'
          Sidekiq::Cron::Job.destroy_all!
          Rails.logger.info 'Sidekiq shut down successfully.'
        end
      end
      Sidekiq::Cron.configure { |config| config.default_namespace = 'cm_cron' }
    end

    initializer 'cm_admin.importmap', before: 'importmap' do |app|
      # NOTE: this will add pins from this engine to the main app
      # https://github.com/rails/importmap-rails#composing-import-maps
      app.config.importmap.paths << root.join('config/importmap.rb')

      # Ensure cm-admin JS assets are in the load path before importmap builds pins
      app.config.assets.paths << root.join('app/assets/javascripts')

      # NOTE: something about cache; I did not look into it.
      # https://github.com/rails/importmap-rails#sweeping-the-cache-in-development-and-test
      app.config.importmap.cache_sweepers << root.join('app/assets/javascripts')
      app.config.importmap.cache_sweepers << root.join('vendor/javascript')
    end

    # Propshaft configuration: add common asset paths
    initializer 'cm_admin.propshaft_paths', after: 'propshaft' do |app|
      app.config.assets.paths << root.join('vendor/javascript') if root.join('vendor/javascript').exist?
      app.config.assets.paths << Rails.root.join('app/assets/builds') if Rails.root.join('app/assets/builds').exist?
      app.config.assets.paths << Rails.root.join('public/assets') if Rails.root.join('public/assets').exist?
    end

    # Propshaft automatically includes assets from engine paths
    # No additional configuration needed for asset loading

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

      if ActiveRecord::Base.connection.data_sources.include?('cm_platform_settings') && defined?(::CmPlatformSetting)

        ::CmPlatformSetting.sync_project_settings_to_config
      end
    end
  end
end
