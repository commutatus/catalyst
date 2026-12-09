require "rails/generators"

module Catalyst
  module Generators
    class AddScheduledQueriesGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_scheduled_queries
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_ct_scheduled_queries.tt", "db/migrate/#{timestamp}_create_ct_scheduled_queries.rb"

        say "\n✅ Scheduled Queries setup complete!"
        say "⚙️  Run `rails db:migrate`, then add Catalyst::ScheduledQuery and Catalyst::ScheduledQueryLog to config.included_models.\n"
      end
    end
  end
end
