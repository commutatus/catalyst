require 'rails/generators'

module CmAdmin
  module Generators
    class AddCronJobNotificationsGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_cron_job_notifications
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        copy_file "migrations/add_notification_emails_to_cm_cron_jobs.rb", "db/migrate/#{timestamp}_add_notification_emails_to_cm_cron_jobs.rb"
        sleep(1)
        timestamp = (timestamp.to_i + 1).to_s
        copy_file "migrations/create_cm_webhooks.rb", "db/migrate/#{timestamp}_create_cm_webhooks.rb"
        say "\n"
        say "Email notifications and webhook support added successfully!"
        say "Cron jobs can now send notifications via email and webhooks."
        say "\n"
        say "Features added:"
        say "  - Email notification support for cron jobs"
        say "  - Webhook URL support for multiple webhook endpoints"
        say "  - Polymorphic webhook association (reusable for other models)"
        say "\n"
        say "Next steps:"
        say "1. Run `rails db:migrate`"
        say "2. Add webhook functionality to your models:"
        say "     has_many :webhooks, as: :webhookable, dependent: :destroy"
        say "     accepts_nested_attributes_for :webhooks, allow_destroy: true"
        say "\n"
      end
    end
  end
end
