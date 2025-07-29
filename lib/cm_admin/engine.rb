require 'rails'
require 'importmap-rails'
require 'cm_admin/version_manager'
require 'sidekiq'
require 'sidekiq-cron'
require 'chartkick'
require 'groupdate'

# Load all dashboard-related files in the correct order
require 'cm_admin/models/widget'
require 'cm_admin/models/dashboard'
require 'cm_admin/dsl/dashboard_methods'
require 'cm_admin/view_helpers/dashboard_helper'
require 'cm_admin/view_helpers/dashboard_display_helper'
require 'cm_admin/dashboard'

module CmAdmin
  class Engine < ::Rails::Engine
    isolate_namespace CmAdmin

    initializer 'RailsAdmin precompile hook', group: :all do |app|
      app.config.assets.precompile += %w[
        cm_admin/cm_admin.css
        cm_admin/cm_session.css
        cm_admin/custom.js
        cm_admin/custom.css
        chartkick.js
      ]
    end

    initializer 'field_error_proc' do |_app|
      ActionView::Base.field_error_proc = proc do |html_tag, _instance|
        html_tag.html_safe
      end
    end

    initializer "cm_admin.helpers", after: :load_config_initializers do |app|
      # Dashboard related files
      require 'cm_admin/view_helpers/dashboard_helper'
      require 'cm_admin/view_helpers/dashboard_display_helper'
      
      # Register helpers to make them available in views and controllers
      app.config.to_prepare do
        ActionController::Base.helper CmAdmin::ViewHelpers::DashboardHelper
        ActionController::Base.helper CmAdmin::ViewHelpers::DashboardDisplayHelper
      end
      
      # Include the helpers in ActionController and ActionView
      ActiveSupport.on_load(:action_controller) do
        include CmAdmin::Dashboard if defined?(CmAdmin::Dashboard)
        include CmAdmin::ViewHelpers::DashboardHelper if defined?(CmAdmin::ViewHelpers::DashboardHelper)
      end
      
      ActiveSupport.on_load(:action_view) do
        include CmAdmin::ViewHelpers::DashboardHelper if defined?(CmAdmin::ViewHelpers::DashboardHelper)
        include CmAdmin::ViewHelpers::DashboardDisplayHelper if defined?(CmAdmin::ViewHelpers::DashboardDisplayHelper)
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
  end
end
