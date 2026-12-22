require "rails/generators"

module Catalyst
  module Generators
    class AddEmailUnsubscriptionsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_email_unsubscriptions
        timestamp = Time.now.utc.strftime("%Y%m%d%H%M%S").to_i
        template "migrations/create_ct_email_unsubscriptions.tt",
          "db/migrate/#{timestamp}_create_ct_email_unsubscriptions.rb"
        template "migrations/add_email_purpose_to_ct_email_logs.tt", "db/migrate/#{timestamp + 1}_add_email_purpose_to_ct_email_logs.rb"

        say "\n✅ Email unsubscriptions setup complete!"
        say "⚙️  Run `rails db:migrate` to create ct_email_unsubscriptions and add `email_purpose` to ct_email_logs."
        say "\n📌 Add Catalyst::EmailUnsubscription to config.included_models to manage unsubscriptions in the admin.\n"
      end
    end
  end
end
