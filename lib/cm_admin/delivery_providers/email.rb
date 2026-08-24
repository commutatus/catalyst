module CmAdmin
  module DeliveryProviders
    class Email
      def deliver(user:, otp:)
        project_name = Rails.configuration.x.project_settings.name
        CmAdmin.send_email(
          to: user.email,
          subject: "#{otp} is your OTP for #{project_name}",
          partial_file_path: 'cm_admin/mailers/otp/otp_email',
          partial_locals: { otp: otp, project_name: project_name }
        )
      end
    end
  end
end
