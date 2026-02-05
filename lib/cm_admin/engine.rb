require 'rails'
require 'importmap-rails'
require 'sidekiq'
require 'sidekiq-cron'
require 'lexxy'
require 'i18n/backend/active_record'

module CmAdmin
  class Engine < Rails::Engine
    isolate_namespace CmAdmin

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

      # NOTE: something about cache; I did not look into it.
      # https://github.com/rails/importmap-rails#sweeping-the-cache-in-development-and-test
      app.config.importmap.cache_sweepers << root.join('app/assets/javascripts')
      app.config.importmap.cache_sweepers << root.join('vendor/javascript')
    end

    # NOTE: add engine manifest to precompile assets in production
    initializer 'cm_admin.assets' do |app|
      app.config.assets.paths << root.join('vendor/javascript')
      app.config.assets.paths << Lexxy::Engine.root.join("app/assets/stylesheets")
      app.config.assets.precompile += %w[cm_admin_manifest lexxy.js]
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
    end

    # Configure i18n backend for cm_admin
    initializer 'cm_admin.i18n' do |_app|
      # Only configure if i18n_active_record is available and translations table exists
      if defined?(I18n::Backend::ActiveRecord) && 
         ActiveRecord::Base.connection.table_exists?('translations')
        
        I18n.backend = I18n::Backend::Chain.new(
          I18n::Backend::ActiveRecord.new, # DB-backed translations (editable at runtime)
          I18n.backend # fallback to the default Simple backend
        )

        I18n::Backend::ActiveRecord.configure do |config|
          config.cache_translations = true # defaults to false
          config.scope = 'cm_admin' # defaults to nil, won't be used
        end
      end
    end
  end
end
