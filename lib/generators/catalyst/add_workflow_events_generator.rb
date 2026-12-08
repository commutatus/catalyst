require "rails/generators"

module Catalyst
  module Generators
    class AddWorkflowEventsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_workflow_events
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_ct_workflow_events.tt", "db/migrate/#{timestamp}_create_ct_workflow_events.rb"

        say "\nWorkflow event setup complete."
        say "Run rails db:migrate to create the ct_workflow_events table."
      end
    end
  end
end
