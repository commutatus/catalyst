require "rails/generators"

module Catalyst
  module Generators
    class AddStateTransitionsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_state_transitions
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_ct_state_transitions.tt", "db/migrate/#{timestamp}_create_ct_state_transitions.rb"

        say "\n✅ State transitions setup complete!"
        say "⚙️  Run `rails db:migrate` to create the ct_state_transitions table.\n"
      end
    end
  end
end
