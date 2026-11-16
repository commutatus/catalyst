require "rails/generators"

module CmAdmin
  module Generators
    class AddNotificationsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_notifications
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_cm_notifications.tt", "db/migrate/#{timestamp}_create_cm_notifications.rb"

        say "\n"
        say "In-app notifications added."
        say "\n"
        say "Next steps:"
        say "1. Run `rails db:migrate`"
        say "2. Notify users from anywhere, for example a job:"
        say "     CmAdmin.notify(user, title: \"Report ready\", type: :success, link: \"/cm_admin/reports/1\")"
        say "\n"
      end
    end
  end
end
