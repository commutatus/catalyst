require "rails/generators"

module Catalyst
  module Generators
    class AddWorkflowsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_workflows
        template "migrations/create_ct_workflows.tt", "db/migrate/#{Time.now.strftime("%Y%m%d%H%M%S")}_create_ct_workflows.rb"

        say "\n✅ Workflows added."
        say "👉 Add `Catalyst::Workflow, Catalyst::WorkflowRun, Catalyst::WorkflowVersion` to `config.included_models` in `catalyst.rb`."
        say "⚙️  Run `rails db:migrate`, grant roles the Workflow permissions, and restart Sidekiq so the dispatcher is scheduled.\n"
      end
    end
  end
end
