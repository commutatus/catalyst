require "rails/generators"

module Catalyst
  module Generators
    class AddOtpRequestsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_otp_requests
        timestamp = Time.now.strftime("%Y%m%d%H%M%S")
        template "migrations/create_otp_requests.tt", "db/migrate/#{timestamp}_create_otp_requests.rb"

        say "\n✅ OtpRequests setup complete!"
        say "⚙️  Run `rails db:migrate` to create the otp_requests table."
        say "\n📌 Add the following to your User model:"
        say "  has_many :otp_requests, dependent: :destroy"
        say "  include OtpAuthenticatable"
        say "\n📌 The otp_requests table includes an optional `email` citext field"
        say "   for OTP-based signup via GraphQL API (no user record required).\n"
      end
    end
  end
end
