require 'rails'
require 'importmap-rails'
require 'cm_admin/version_manager'

unless ENV['IS_LAMBDA']
  require 'sidekiq'
  require 'sidekiq/cron'
end
module CmAdmin
  class Engine < Rails::Engine
    isolate_namespace CmAdmin

    unless ENV['IS_LAMBDA']
      initializer 'RailsAdmin precompile hook', group: :all do |app|
        app.config.assets.precompile += %w[
          cm_admin/cm_admin.css
          cm_admin/cm_session.css
          cm_admin/custom.js
          cm_admin/custom.css
        ]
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
        app.config.importmap.paths << root.join('config/importmap.rb')
        app.config.importmap.cache_sweepers << root.join('app/assets/javascripts')
      end

      initializer 'cm_admin.assets' do |app|
        app.config.assets.precompile += %w[cm_admin_manifest]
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
  end
end
