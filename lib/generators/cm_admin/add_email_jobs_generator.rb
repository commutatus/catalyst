require 'rails/generators'

module CmAdmin
  module Generators
    class AddEmailJobsGenerator < Rails::Generators::Base
      source_root File.expand_path('templates', __dir__)

      def add_email_jobs
        timestamp = Time.now.strftime('%Y%m%d%H%M%S')
        template 'migrations/create_cm_email_jobs.tt', "db/migrate/#{timestamp}_create_cm_email_jobs.rb"

        say "\n✅ Email Jobs setup complete!"
        say "⚙️  Run `rails db:migrate` to create the cm_email_jobs table.\n"
      end
    end
  end
end
