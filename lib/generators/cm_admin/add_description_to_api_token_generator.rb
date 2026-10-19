module CmAdmin
  module Generators
    class AddDescriptionToApiToken < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_description_to_api_token
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        template "migrations/add_description_to_api_token.tt", "db/migrate/#{timestamp}_add_description_to_api_token.rb"
      end
    end
  end
end
