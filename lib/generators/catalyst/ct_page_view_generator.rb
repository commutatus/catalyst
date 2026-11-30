require "rails/generators"

module Catalyst
  module Generators
    class CtPageViewGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_migration
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/ct_page_view.tt", "db/migrate/#{timestamp}_create_ct_page_views.rb"

        puts "\n✅ Migration created!"
        puts "⚙️  Run `rails db:migrate` to apply the changes.\n"
      end
    end
  end
end
