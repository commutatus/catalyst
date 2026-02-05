require 'rails/generators'

module CmAdmin
  module Generators
    class AddTranslationGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_translation_setup
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        
        migration_path = "db/migrate/#{timestamp}_create_translations.rb"
        copy_file "migrations/create_translations.rb", migration_path

        puts "\n✅ Translation setup complete!"
        puts "⚙️  Then run `rails db:migrate` to apply the migration.\n"
      end
    end
  end
end
