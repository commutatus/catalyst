require "rails/generators"

module Catalyst
  module Generators
    class AddCronJobNotificationsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_cron_job_notifications
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_ct_notifiables.tt", "db/migrate/#{timestamp}_create_ct_notifiables.rb"

        say "\n"
        say "Notification system added successfully!"
        say "Models can now send notifications via email and webhooks using a unified notifiable system."
        say "\n"
        say "Features added:"
        say "  - Unified Catalyst::Notifiable model for email and webhook notifications"
        say "  - Polymorphic association (reusable for any model)"
        say "  - Email and webhook type support via enum"
        say "\n"
        say "Next steps:"
        say "1. Run `rails db:migrate`"
        say "2. Add notifiable functionality to your models:"
        say "     has_many :notifiables, as: :notifiable, dependent: :destroy"
        say "     accepts_nested_attributes_for :notifiables, allow_destroy: true"
        say "\n"
      end
    end
  end
end
