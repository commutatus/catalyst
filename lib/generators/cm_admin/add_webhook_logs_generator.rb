require 'rails/generators'

module CmAdmin
  module Generators
    class AddWebhookLogsGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_webhook_logs
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        template 'migrations/create_cm_webhook_logs.tt', "db/migrate/#{timestamp}_create_cm_webhook_logs.rb"

        say "\n✅ Webhook Logs setup complete!"
        say "⚙️  Run `rails db:migrate` to create the cm_webhook_logs table.\n"
      end
    end
  end
end
