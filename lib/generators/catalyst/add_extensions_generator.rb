require "rails/generators"

module Catalyst
  module Generators
    class AddExtensionsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_extensions
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_ct_extensions.tt", "db/migrate/#{timestamp}_create_ct_extensions.rb"

        puts "\n✅ Migration complete!"
        puts "⚙️run `rails db:migrate`, then add Catalyst::Extension to config.included_models\n"
      end
    end
  end
end
