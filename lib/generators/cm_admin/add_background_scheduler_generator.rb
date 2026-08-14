require 'rails/generators'

module CmAdmin
  module Generators
    class AddBackgroundSchedulerGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)
      class_option :adapter, type: :string, default: 'solid_queue', desc: 'Queue adapter: solid_queue or sidekiq'

      def add_scheduler_config
        if options[:adapter] == 'sidekiq'
          add_schedule_task
        else
          add_recurring_task
        end
      end

      private

      def add_schedule_task
        schedule_path = Rails.root.join('config/schedule.yml')
        task_key = 'cm_admin_cron_scheduler'
        task_config = { 'cron' => '* * * * *', 'class' => 'CronJobSchedulerJob', 'queue' => 'cm_jobs' }

        config = if File.exist?(schedule_path)
                   YAML.load_file(schedule_path) || {}
                 else
                   {}
                 end

        return if config.key?(task_key)

        config[task_key] = task_config
        File.write(schedule_path, config.to_yaml)
        say "📝 Added `cm_admin_cron_scheduler` to config/schedule.yml"
        say "🚀 Start Sidekiq with `bundle exec sidekiq`\n"
      end

      def add_recurring_task
        recurring_path = Rails.root.join('config/recurring.yml')
        task_key = 'cm_admin_cron_scheduler'
        task_config = { 'class' => 'CronJobSchedulerJob', 'schedule' => 'every minute', 'queue_name' => 'cm_jobs' }

        config = if File.exist?(recurring_path)
                   YAML.load_file(recurring_path) || {}
                 else
                   {}
                 end

        config['default'] ||= {}
        return if config['default'].key?(task_key)

        config['default'][task_key] = task_config
        File.write(recurring_path, config.to_yaml)
        say "📝 Added `cm_admin_cron_scheduler` to config/recurring.yml"
        say "🚀 Start SolidQueue with `bin/jobs`\n"
      end
    end
  end
end
