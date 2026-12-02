require "rails/generators"

module Catalyst
  module Generators
    class FormDraftGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_migration
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/form_draft.tt", "db/migrate/#{timestamp}_create_ct_form_drafts.rb"

        puts "\n✅ Migration created!"
        puts "⚙️  Run `rails db:migrate` to apply the changes.\n"
      end
    end
  end
end
