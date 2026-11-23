require "rails/generators"

module Catalyst
  module Generators
    class AddBotTranscriptionsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_migrations
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_ct_bot_transcriptions.tt", "db/migrate/#{timestamp}_create_ct_bot_transcriptions.rb"

        puts "\n✅ Migration complete!"

        puts "👉 Add `Catalyst::BotTranscription` to `config.included_models` in `zcm_admin.rb`"
        puts "⚙️ run `rails db:migrate`\n"
      end
    end
  end
end
