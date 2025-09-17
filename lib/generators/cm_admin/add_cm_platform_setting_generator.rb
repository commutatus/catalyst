require 'rails/generators'

module CmAdmin
  module Generators
    class AddCmPlatformSettingGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_scheduler
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        copy_file "migrations/create_cm_platform_settings.rb", "db/migrate/#{timestamp}_create_cm_platform_settings.rb"
        copy_file 'initializers/platform_settings.rb', 'config/initializers/platform_settings.rb'

        puts "\n✅ Migration complete!"

        puts "⚙️run `rails db:migrate`\n"
      end
    end
  end
end
