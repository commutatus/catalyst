require "rails/generators"

module Catalyst
  module Generators
    class AddWebhookEventsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_webhook_events
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_cm_webhook_events.tt", "db/migrate/#{timestamp}_create_cm_webhook_events.rb"

        say "\n✅ Webhook Events setup complete!"
        say "⚙️  Run `rails db:migrate` to create the ct_webhook_events table.\n"
      end
    end
  end
end
