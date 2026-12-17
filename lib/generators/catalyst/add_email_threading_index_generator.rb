require "rails/generators"

module Catalyst
  module Generators
    class AddEmailThreadingIndexGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_references_index
        timestamp = Time.now.utc.strftime("%Y%m%d%H%M%S").to_i
        template "migrations/add_references_index_to_ct_email_logs.tt",
          "db/migrate/#{timestamp}_add_references_index_to_ct_email_logs.rb"

        say "\n✅ Email threading index setup complete!"
        say "⚙️  Run `rails db:migrate` to add the index on `references` to ct_email_logs.\n"
      end
    end
  end
end
