require "rails/generators"

module Catalyst
  module Generators
    class AddMcpOauthGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_migrations
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_ct_oauth_tables.tt", "db/migrate/#{timestamp}_create_ct_oauth_tables.rb"

        puts "\n✅ Migration complete!"
        puts "👉 Set `config.mcp_oauth_enabled = true` in your catalyst initializer"
        puts "⚙️ run `rails db:migrate`\n"
      end
    end
  end
end
