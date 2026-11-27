require "rails/generators"

module Catalyst
  module Generators
    class CtCronImprovementsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_notification_emails
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/add_notification_emails_to_ct_cron_jobs.tt", "db/migrate/#{timestamp}_add_notification_emails_to_ct_cron_jobs.rb"
        rake "db:migrate"

        puts "\n"
        puts "Cron job improvements added successfully!"
        puts "The notification_emails field has been added to ct_cron_jobs table."
      end
    end
  end
end
