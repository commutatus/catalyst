require 'rails'
require 'importmap-rails'
require 'sidekiq'
require 'sidekiq-cron'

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
    end

    # NOTE: add engine manifest to precompile assets in production
    initializer 'cm_admin.assets' do |app|
      app.config.assets.precompile += %w[cm_admin_manifest]
    end

    initializer "cm_admin.append_assets_path" do |app|
      app.config.assets.paths << root.join("app/assets/javascripts")
    end

    initializer "cm_admin.cache" do |app|
      app.config.cm_admin_cache_store = :memory_store
    end
  end
end
