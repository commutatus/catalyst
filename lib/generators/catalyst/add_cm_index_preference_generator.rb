require "rails/generators"

module Catalyst
  module Generators
    class AddCmIndexPreferenceGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_scheduler
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_cm_index_preferences.tt", "db/migrate/#{timestamp}_create_cm_index_preferences.rb"
        copy_file "initializers/constants.rb", "config/initializers/constants.rb"

        puts "\n✅ Migration complete!"

        puts "⚙️run `rails db:migrate`\n"
      end
    end
  end
end
