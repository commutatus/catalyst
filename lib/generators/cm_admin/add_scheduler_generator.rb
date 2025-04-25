require 'rails/generators'

module CmAdmin
  module Generators
    class AddSchedulerGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_scheduler
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        copy_file "scheduler/migrate/migrate_cm_cron_jobs.rb", "db/migrate/#{timestamp}_create_cm_cron_jobs.rb"
        sleep(1)
        copy_file "scheduler/migrate/migrate_cm_cron_job_logs.rb", "db/migrate/#{Time.now.strftime('%Y%m%d%H%M%S')}_create_cm_cron_job_logs.rb"

        say "\n✅ Scheduler setup complete!"
        say "👉 Add `CmCronJob, CmCronJobLog` to `config.included_models` in `zcm_admin.rb`"
        say "⚙️  Then run `rails db:migrate` and start Sidekiq.\n"
      end
    end
  end
end
