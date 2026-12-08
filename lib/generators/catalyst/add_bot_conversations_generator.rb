require "rails/generators"

module Catalyst
  module Generators
    class AddBotConversationsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_migrations
        timestamp = Time.now
        %w[create_ruby_llm_records create_ct_bot_conversations create_ct_bot_messages
          create_ct_bot_artifacts add_is_catalyst_ai_enabled_to_ct_roles]
          .each do |migration|
          template "migrations/#{migration}.tt", "db/migrate/#{timestamp.strftime("%Y%m%d%H%M%S")}_#{migration}.rb"
          timestamp += 2.seconds
        end

        puts "\n✅ Migration complete!"

        puts "👉 Add `Catalyst::BotConversation, Catalyst::BotMessage, Catalyst::RubyLlmUsage` to `config.included_models` in `catalyst.rb`"
        puts "👉 Enable Catalyst AI on a role to show the chat widget (`is_catalyst_ai_enabled`)"
        puts "⚙️ run `rails db:migrate`\n"
      end
    end
  end
end
