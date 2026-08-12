require 'rails/generators'

module CmAdmin
  module Generators
    class AddSchedulerGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_scheduler
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        template "migrations/migrate_cm_cron_jobs.tt", "db/migrate/#{timestamp}_create_cm_cron_jobs.rb"
        sleep(1)
        template "migrations/migrate_cm_cron_job_logs.tt", "db/migrate/#{Time.now.strftime('%Y%m%d%H%M%S')}_create_cm_cron_job_logs.rb"
        add_recurring_task

        say "\n✅ Scheduler setup complete!"
        say "👉 Add `CmCronJob, CmCronJobLog` to `config.included_models` in `zcm_admin.rb`"
        say "⚙️  Then run `rails db:migrate`"
        say "🚀 Start SolidQueue with `bin/jobs`\n"
      end

      private

      def add_recurring_task
        recurring_path = Rails.root.join('config/recurring.yml')
        task_key = 'cm_admin_cron_scheduler'
        task_config = { 'class' => 'CronJobSchedulerJob', 'schedule' => 'every minute' }

        config = if File.exist?(recurring_path)
                   YAML.load_file(recurring_path) || {}
                 else
                   {}
                 end

        %w[development test staging production].each do |env|
          config[env] ||= {}
          config[env][task_key] = task_config
        end

        File.write(recurring_path, config.to_yaml)
        say "📝 Added `cm_admin_cron_scheduler` to config/recurring.yml"
      end
    end
  end
end
