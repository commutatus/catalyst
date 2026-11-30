require "rails/generators"

module Catalyst
  module Generators
    class AddCtPlatformSettingGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_scheduler
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_ct_platform_settings.tt", "db/migrate/#{timestamp}_create_ct_platform_settings.rb"

        puts "\n✅ Migration complete!"

        puts "⚙️run `rails db:migrate`\n"
      end
    end
  end
end
