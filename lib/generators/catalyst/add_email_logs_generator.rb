require "rails/generators"

module Catalyst
  module Generators
    class AddEmailLogsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_email_logs
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_ct_email_logs.tt", "db/migrate/#{timestamp}_create_ct_email_logs.rb"

        say "\n✅ Email Logs setup complete!"
        say "⚙️  Run `rails db:migrate` to create the ct_email_logs table.\n"
      end
    end
  end
end
