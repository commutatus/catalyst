require 'rails/generators'

module CmAdmin
  module Generators
    class AddCmIndexPreferenceGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_scheduler
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        copy_file "migrations/create_cm_index_preferences.rb", "db/migrate/#{timestamp}_create_cm_index_preferences.rb"
        copy_file 'initializers/constants.rb', 'config/initializers/constants.rb'

        puts "\n✅ Migration complete!"

        puts "⚙️run `rails db:migrate`\n"
      end
    end
  end
end
