require 'rails/generators'

module CmAdmin
  module Generators
    class AddCronJobGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      # The job's display name, e.g. "Purge expired form drafts".
      argument :job_name, type: :string, banner: 'JOB_NAME'

      # The shell command the job runs, e.g. bin/rails runner "...".
      class_option :command, type: :string, required: true,
        desc: 'Shell command the job executes (e.g. bin/rails runner "Model.where(...).destroy_all")'
      class_option :cron, type: :string, default: '@monthly',
        desc: 'Schedule: @hourly/@daily/@weekly/@monthly/@yearly or a 5-field crontab'
      class_option :status, type: :string, default: 'active',
        desc: 'Initial status: active (scheduled) or disabled'
      class_option :notification_emails, type: :string,
        desc: 'Comma-separated email addresses for failure notifications'

      def add_cron_job
        validate_options!
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        file_name = "add_cm_cron_job_#{job_name.parameterize.underscore}"
        template 'migrations/add_cm_cron_job.tt', "db/migrate/#{timestamp}_#{file_name}.rb"

        say "\n✅ Cron job migration created!"
        say "⚙️  Run `rails db:migrate` to create the job."
        say "\nThe job will appear in /cm_admin/cm_cron_jobs. It is created #{status};"
        say "scheduling happens when Sidekiq is running (Redis must be reachable during the migration)."
        say "Check the Cron Jobs admin to enable/disable it or run it manually.\n"
      end

      private

      def command
        options[:command]
      end

      def cron
        options[:cron]
      end

      def status
        options[:status]
      end

      def notification_emails
        options[:notification_emails]
      end

      def migration_class_name
        "AddCmCronJob#{job_name.parameterize.underscore.camelize}"
      end

      def validate_options!
        if job_name.blank?
          raise Thor::Error, 'JOB_NAME is required, e.g. rails g cm_admin:add_cron_job "Purge expired drafts" --command "..."'
        end

        if command.blank?
          raise Thor::Error, '--command is required, e.g. --command \'bin/rails runner "Model.where(...).destroy_all"\''
        end

        unless %w[active disabled].include?(status)
          raise Thor::Error, "Invalid --status #{status.inspect}. Allowed: active, disabled"
        end

        return if cron.match?(/\A@(?:hourly|daily|weekly|monthly|yearly)\z/) ||
          cron.match?(/\A(\S+\s+){4}\S+\z/)

        raise Thor::Error,
          "Invalid --cron #{cron.inspect}. Use @hourly/@daily/@weekly/@monthly/@yearly or a 5-field crontab."
      end
    end
  end
end