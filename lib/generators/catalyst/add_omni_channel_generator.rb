require "rails/generators"

module Catalyst
  module Generators
    class AddOmniChannelGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_omni_channel
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_omni_channel_tables.tt", "db/migrate/#{timestamp}_create_omni_channel_tables.rb"

        say "\n✅ Omni-Channel setup complete!"
        say "⚙️  Run `rails db:migrate` to create the omni-channel tables.\n"
      end
    end
  end
end
