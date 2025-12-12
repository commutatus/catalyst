require 'rails/generators'

module CmAdmin
  module Generators
    class AddCommentsWithMentionsGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_scheduler
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        copy_file "migrations/create_cm_comments.rb", "db/migrate/#{timestamp}_create_cm_comments.rb"
        sleep(2)
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        copy_file "migrations/create_cm_user_mentions.rb", "db/migrate/#{timestamp}_create_cm_user_mentions.rb"

        puts "\n✅ Migration complete!"

        puts "⚙️ run `rails db:migrate`\n"
      end
    end
  end
end
