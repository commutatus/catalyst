module Catalyst
  module DeliveryProviders
    class Email
      def deliver(email:, otp:, record: nil)
        project_name = Rails.configuration.x.project_settings.name
        Catalyst.send_email(
          to: email,
          subject: "#{otp} is your OTP for #{project_name}",
          partial_file_path: "catalyst/mailers/otp/otp_email",
          partial_locals: {otp: otp, project_name: project_name},
          record: record
        )
      end
    end
  end
end
