module Catalyst
  module Generators
    class HashApiTokens < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def hash_api_tokens
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/hash_api_tokens.tt", "db/migrate/#{timestamp}_hash_api_tokens.rb"
      end
    end
  end
end
