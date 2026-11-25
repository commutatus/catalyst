class Catalyst::OtpRequest < ApplicationRecord
  self.table_name = "otp_requests"

  include Auth::OtpRequest

  after_create :send_otp_email
  belongs_to :user
  enum :status, {created: 0, verified: 1, resent: 2, time_out: 3, cancelled: 4}
  enum :delivery_channel, {email: 0}

  validate :otp_sent_recently?, on: :create

  def self.delivery_channel_for(_identifier)
    :email
  end

  def send_otp_email
    project_name = Rails.configuration.x.project_settings.name
    Catalyst.send_email(
      to: user.email,
      subject: "Your #{project_name} OTP is #{otp}",
      partial_file_path: "catalyst/mailers/otp/otp_email",
      partial_locals: {otp:, project_name:}
    )
  end

  private

  def otp_sent_recently?
    return unless user.otp_requests.where("created_at >= ?", 30.seconds.ago).count >= 5

    errors.add(:base, "You’ve reached the resend limit. Please wait 30 seconds before trying again.")
  end
end
