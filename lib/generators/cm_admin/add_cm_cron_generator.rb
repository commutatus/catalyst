require 'rails/generators'

module CmAdmin
  module Generators
    class AddCmCronGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_scheduler
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        template "migrations/migrate_cm_cron_jobs.tt", "db/migrate/#{timestamp}_create_cm_cron_jobs.rb"
        sleep(1)
        template "migrations/migrate_cm_cron_job_logs.tt", "db/migrate/#{Time.now.strftime('%Y%m%d%H%M%S')}_create_cm_cron_job_logs.rb"

        say "\n✅ CmCron setup complete!"
        say "👉 Add `CmCronJob, CmCronJobLog` to `config.included_models` in `zcm_admin.rb`"
        say "⚙️  Then run `rails db:migrate`"
        say "🔄 Then run `rails g cm_admin:add_background_scheduler` to generate adapter config files\n"
      end
    end
  end
end
