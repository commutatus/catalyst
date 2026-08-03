module CmAdmin
  module OtpRequest
    extend ActiveSupport::Concern

    included do
      enum :status, { created: 0, verified: 1, resent: 2, time_out: 3, cancelled: 4 }

      after_create :deliver_otp

      validate :otp_sent_recently?, on: :create

      scope :expired, lambda {
        where(status: %i[resent time_out cancelled]).or(self.unscoped.where(status: :created).where('created_at < ?', DateTime.now - 15.minutes))
      }
      scope :timed_out, -> { where(status: :created).where('created_at < ?', DateTime.now - 15.minutes) }
      scope :unverified, -> { where.not(status: :verified) }
      scope :active, -> { where(status: :created).where('created_at > ?', DateTime.now - 15.minutes) }

      scope :status_filter, lambda { |status|
        return nil unless status.present?

        where(status: status)
      }
    end

    def deliver_otp
      CmAdmin.send_otp(user:, otp:)
    rescue StandardError => e
      Rails.logger.error("CmAdmin: OTP delivery failed: #{e.message}")
      update_column(:status, :cancelled)
    end

    private

    def otp_sent_recently?
      return unless user.otp_requests.where('created_at >= ?', 30.seconds.ago).count >= 5

      errors.add(:base, "You've reached the resend limit. Please wait 30 seconds before trying again.")
    end
  end
end
