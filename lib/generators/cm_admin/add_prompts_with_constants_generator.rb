require 'rails/generators'

module CmAdmin
  module Generators
    class AddPromptsWithConstantsGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_migrations
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        template "migrations/create_cm_prompts.rb.tt", "db/migrate/#{timestamp}_create_cm_prompts.rb"
        sleep(2)
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        template "migrations/create_constant_maps.rb.tt", "db/migrate/#{timestamp}_create_constant_maps.rb"

        puts "\n✅ Migration complete!"

        puts "⚙️ run `rails db:migrate`\n"
      end
    end
  end
end
