module Catalyst
  module Generators
    class AddTokenTypeToApiToken < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_token_type_to_api_token
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/add_token_type_to_api_token.tt", "db/migrate/#{timestamp}_add_token_type_to_api_token.rb"
      end
    end
  end
end
