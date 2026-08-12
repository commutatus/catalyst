require 'rails/generators'

module CmAdmin
  module Generators
    class CmCronImprovementsGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_notification_emails
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        template "migrations/add_notification_emails_to_cm_cron_jobs.tt", "db/migrate/#{timestamp}_add_notification_emails_to_cm_cron_jobs.rb"
        sleep(1)
        template "migrations/add_next_run_at_to_cm_cron_jobs.tt", "db/migrate/#{Time.now.strftime('%Y%m%d%H%M%S')}_add_next_run_at_to_cm_cron_jobs.rb"
        rake 'db:migrate'

        puts "\n"
        puts "Cron job improvements added successfully!"
        puts "The notification_emails and next_run_at fields have been added to cm_cron_jobs table."
      end
    end
  end
end
