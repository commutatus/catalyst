require 'rails/generators'

module CmAdmin
  module Generators
    class AddEmailNotificationsGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_notification_emails
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        copy_file "migrations/add_notification_emails_to_cm_cron_jobs.rb", "db/migrate/#{timestamp}_add_notification_emails_to_cm_cron_jobs.rb"

        puts "\n✅ Migration complete!"

        puts "⚙️ run `rails db:migrate`\n"
      end
    end
  end
end
