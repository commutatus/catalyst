require "rails/generators"

module Catalyst
  module Generators
    class AddSchedulerGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_scheduler
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/migrate_ct_cron_jobs.tt", "db/migrate/#{timestamp}_create_ct_cron_jobs.rb"
        sleep(1)
        template "migrations/migrate_ct_cron_job_logs.tt", "db/migrate/#{Time.now.strftime("%Y%m%d%H%M%S")}_create_ct_cron_job_logs.rb"
        sleep(1)
        template "migrations/add_scheduling_to_ct_cron_jobs.tt",
          "db/migrate/#{Time.now.strftime("%Y%m%d%H%M%S")}_add_scheduling_to_ct_cron_jobs.rb"

        say "\n✅ Scheduler setup complete!"
        say "👉 Add `Catalyst::CronJob, Catalyst::CronJobLog` to `config.included_models` in `catalyst.rb`"
        say "⚙️  Then run `rails db:migrate` and start Sidekiq.\n"
      end
    end
  end
end
