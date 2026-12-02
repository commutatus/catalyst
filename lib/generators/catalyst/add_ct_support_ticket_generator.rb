require "rails/generators"

module Catalyst
  module Generators
    class AddCtSupportTicketGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_ct_support_ticket
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/migrate_ct_support_tickets.tt", "db/migrate/#{timestamp}_create_ct_support_tickets.rb"
        sleep(1)
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/migrate_ct_support_ticket_employees.tt", "db/migrate/#{timestamp}_create_ct_support_ticket_employees.rb"
        sleep(1)
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/add_created_by_to_ct_comments.tt", "db/migrate/#{timestamp}_add_created_by_to_ct_comments.rb"

        say "\n✅ Support ticket setup complete!"
        say "👉 Add `Catalyst::SupportTicket` to `config.included_models` in `catalyst.rb`"
        say "⚙️  Then run `rails db:migrate`\n"
      end
    end
  end
end
