module Catalyst
  module Generators
    class RemoveStatusFromApiToken < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def remove_status_from_api_token
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/remove_status_from_api_token.tt", "db/migrate/#{timestamp}_remove_status_from_api_token.rb"
      end
    end
  end
end
