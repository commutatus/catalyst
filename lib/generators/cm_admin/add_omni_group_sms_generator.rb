require "rails/generators"

module CmAdmin
  module Generators
    class AddOmniGroupSmsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_omni_group_sms
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/add_group_sms_to_omni_channel.tt", "db/migrate/#{timestamp}_add_group_sms_to_omni_channel.rb"

        say "\n✅ Group SMS setup complete!"
        say "⚙️  Run `rails db:migrate` to add group SMS columns to cm_conversations.\n"
      end
    end
  end
end
