require "rails/generators"

module Catalyst
  module Generators
    class AddWebhookEventRecipientGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_webhook_event_recipient
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/add_recipient_to_ct_webhook_events.tt", "db/migrate/#{timestamp}_add_recipient_to_ct_webhook_events.rb"

        say "\n✅ Recipient link setup complete!"
        say "⚙️  Run `rails db:migrate` to add the recipient columns to ct_webhook_events.\n"
      end
    end
  end
end
