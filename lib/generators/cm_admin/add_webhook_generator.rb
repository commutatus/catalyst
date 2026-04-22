require 'rails/generators'

module CmAdmin
  module Generators
    class AddWebhookGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_webhook
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        copy_file "migrations/create_cm_webhooks.rb", "db/migrate/#{timestamp}_create_cm_webhooks.rb"

        say "\n"
        say "CmWebhook model created successfully!"
        say "CmWebhook can now be used as a polymorphic association for webhook URLs."
        say "Example usage in models:"
        say "  has_many :webhooks, as: :webhookable, dependent: :destroy"
        say "  accepts_nested_attributes_for :webhooks, allow_destroy: true"
        say "\n"
        say "Next steps:"
        say "1. Run `rails db:migrate`"
        say "2. Add webhook functionality to your models as needed"
        say "\n"
      end
    end
  end
end
