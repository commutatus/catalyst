require "rails/generators"

module Catalyst
  module Generators
    class AddRubyLlmPersistenceGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_migrations
        timestamp = Time.now
        %w[create_ruby_llm_records add_ruby_llm_persistence_to_ct_bot].each do |migration|
          template "migrations/#{migration}.tt", "db/migrate/#{timestamp.strftime("%Y%m%d%H%M%S")}_#{migration}.rb"
          timestamp += 2.seconds
        end

        puts "\n✅ Migration complete!"

        puts "⚙️ run `rails db:migrate`\n"
        puts "ℹ️  Existing Catalyst AI messages keep working: `files` attachments are renamed to `attachments`,"
        puts "   and conversations are linked to the default bot model in `ruby_llm_models`.\n"
      end
    end
  end
end
