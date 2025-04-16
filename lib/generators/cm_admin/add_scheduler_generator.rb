require 'rails/generators'

module CmAdmin
  module Generators
    class AddSchedulerGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_scheduler
        # Add Sidekiq and Sidekiq Scheduler gems
        gem "sidekiq"
        gem "sidekiq-cron", require: false

        Bundler.with_unbundled_env { run "bundle install" }

        # Copy models and CmAdmin concerns
        copy_file "scheduler/models/cm_cron_job.rb", "app/models/cm_cron_job.rb"
        copy_file "scheduler/models/cm_cron_job_log.rb", "app/models/cm_cron_job_log.rb"

        copy_file "scheduler/models/concerns/cm_admin/cm_cron_job.rb", "app/models/concerns/cm_admin/cm_cron_job.rb"
        copy_file "scheduler/models/concerns/cm_admin/cm_cron_job_log.rb", "app/models/concerns/cm_admin/cm_cron_job_log.rb"

        # Generate migration files with unique timestamps
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        copy_file "scheduler/migrate/migrate_cm_cron_jobs.rb", "db/migrate/#{timestamp}_create_cm_cron_jobs.rb"
        sleep(1)
        copy_file "scheduler/migrate/migrate_cm_cron_job_logs.rb", "db/migrate/#{Time.now.strftime('%Y%m%d%H%M%S')}_create_cm_cron_job_logs.rb"

        # Update Sidekiq initializer
        initializer_path = "config/initializers/sidekiq.rb"
        unless File.exist?(initializer_path)
          create_file initializer_path, <<-'RUBY'
require 'sidekiq'
require 'sidekiq-cron'

Sidekiq.configure_server do |config|
  config.on(:startup) do
    Rails.logger.info 'Loading Sidekiq schedules...'
    CMCronJob.all.each do |cron_job|
      cron_job.schedule_job
    end
    Rails.logger.info 'Sidekiq schedules loaded successfully.'
  end
end

Sidekiq::Cron.configure { |config| config.default_namespace = 'cm_cron' }
          RUBY
        end

        # Update application config to include Sidekiq and Sidekiq-Cron
        insert_into_file "config/application.rb", after: "require_relative 'boot'\n" do
          <<-'RUBY'
require 'sidekiq'
require 'sidekiq/web'
require 'sidekiq/cron/web'
          RUBY
        end

        # Copy Sidekiq-related files
        directory "scheduler/sidekiq", "app/sidekiq"

        puts "Scheduler setup complete! Don't forget to add `CmCronJob, CmCronJobLog` inside the config.included_models in zcm_admin.rb and run `rails db:migrate` and start Sidekiq."
      end
    end
  end
end