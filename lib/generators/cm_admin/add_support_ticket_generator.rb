require 'rails/generators'

module CmAdmin
  module Generators
    class AddSchedulerGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_scheduler
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        copy_file "migrations/migrate_cm_support_tickets.rb", "db/migrate/#{timestamp}_create_cm_support_tickets.rb"

        say "\n✅ Support ticket setup complete!"
        say "👉 Add `CmSupportTicket` to `config.included_models` in `zcm_admin.rb`"
        say "⚙️  Then run `rails db:migrate`\n"
      end
    end
  end
end
