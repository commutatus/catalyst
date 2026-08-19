class OtpRequest < ApplicationRecord
  belongs_to :user, optional: true

  enum :status, { created: 0, verified: 1, resent: 2, time_out: 3, cancelled: 4 }
  enum :delivery_channel, { email: 0, phone: 1 }

  after_create :deliver_otp

  validate :validate_otp_sent_recently, on: :create

  scope :timed_out, -> { where(status: :created).where('created_at < ?', 15.minutes.ago) }
  scope :active, -> { where(status: :created).where('created_at > ?', 15.minutes.ago) }

  def deliver_otp
    if user.present?
      CmAdmin.send_otp(user:, otp:, template: :otp, channel: delivery_channel)
    elsif email.present?
      CmAdmin.send_otp_email(email:, otp:)
    end
  rescue StandardError => e
    Rails.logger.error("CmAdmin: OTP delivery failed: #{e.message}")
    Airbrake.notify(e) if defined?(Airbrake)
    update_column(:status, :cancelled)
  end

  private

  def validate_otp_sent_recently
    if user.present?
      return unless user.otp_requests.where('created_at >= ?', 30.seconds.ago).count >= 5
    elsif email.present?
      return unless OtpRequest.where(email: email).where('created_at >= ?', 30.seconds.ago).count >= 5
    else
      return
    end

    errors.add(:base, "You've reached the resend limit. Please wait 30 seconds before trying again.")
  end
end
