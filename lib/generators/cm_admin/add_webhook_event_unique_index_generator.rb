require "rails/generators"

module CmAdmin
  module Generators
    class AddWebhookEventUniqueIndexGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_webhook_event_unique_index
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/add_unique_index_to_cm_webhook_events.tt", "db/migrate/#{timestamp}_add_unique_index_to_cm_webhook_events.rb"

        say "\n✅ Webhook dedupe index setup complete!"
        say "⚙️  Run `rails db:migrate` to enforce unique (cm_service, event_id, event_type) on cm_webhook_events.\n"
      end
    end
  end
end
