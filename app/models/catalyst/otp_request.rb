class Catalyst::OtpRequest < ApplicationRecord
  self.table_name = "otp_requests"

  belongs_to :user, class_name: Catalyst.config.user_class.to_s, optional: true
  OTP_EXPIRY_IN_MINUTES = 15
  MAX_VERIFY_ATTEMPTS = 5

  enum :status, {created: 0, verified: 1, resent: 2, time_out: 3, cancelled: 4}
  enum :delivery_channel, {email: 0, phone: 1}

  after_create :deliver_otp

  validate :validate_otp_sent_recently, on: :create

  scope :timed_out, -> { where(status: :created).where("created_at < ?", OTP_EXPIRY_IN_MINUTES.minutes.ago) }
  scope :active, -> { where(status: :created).where("created_at > ?", OTP_EXPIRY_IN_MINUTES.minutes.ago) }

  def deliver_otp
    send_otp
  rescue => e
    Rails.logger.error("Catalyst: OTP delivery failed: #{e.message}")
    Catalyst.report_error(e)
    update_column(:status, :cancelled)
  end

  def self.delivery_channel_for(identifier)
    return Catalyst.config.otp_delivery_channel unless Catalyst.config.otp_delivery_channel == :phone_or_email
    return :phone if identifier.blank?

    identifier.to_s.include?("@") ? :email : :phone
  end

  def self.generate!(user: nil, email: nil, delivery_channel: :email)
    user ||= Catalyst.config.user_class.find_by(email: email) if email.present?
    conditions = user.present? ? {user_id: user.id} : {email:}
    otp_requests = where(conditions)
    otp = rand(100_000..999_999)

    transaction do
      otp_requests.timed_out.update_all(status: :time_out, expired_at: DateTime.now)
      otp_requests.active.update_all(status: :cancelled, expired_at: DateTime.now)

      create!(otp:, status: :created, delivery_channel:, **conditions)
    end
  end

  def self.verify?(otp:, user: nil, email: nil)
    return false if otp.blank?

    user ||= Catalyst.config.user_class.find_by(email: email) if email.present?
    return false if user.blank? && email.blank?

    conditions = user.present? ? {user_id: user.id} : {email:}

    otp_requests = where(conditions)
    otp_requests.timed_out.update_all(status: :time_out, expired_at: DateTime.now)

    active_otp = otp_requests.active.last
    return false unless active_otp&.claim_attempt && active_otp.otp.to_s == otp.to_s

    verified = otp_requests.active.where(id: active_otp.id, status: :created)
      .update_all(status: :verified, verified_at: DateTime.now)
    return false unless verified == 1

    otp_requests.active.update_all(status: :cancelled, expired_at: DateTime.now)
    active_otp.reload.after_verified
    true
  end

  def claim_attempt
    attempts = with_lock { Rails.cache.increment("catalyst/otp_attempts/#{id}", 1, expires_in: OTP_EXPIRY_IN_MINUTES.minutes) }
    attempts.to_i <= MAX_VERIFY_ATTEMPTS
  end

  private

  def send_otp
    channel = (delivery_channel || Catalyst.config.otp_delivery_channel || :email).to_sym

    case channel
    when :phone
      deliver_via_phone
    when :phone_or_email
      deliver_via_email
      deliver_via_phone
    else
      deliver_via_email
    end
  end

  def deliver_via_email
    Catalyst::DeliveryProviders::Email.new.deliver(email: email.presence || user&.email, otp: otp, record: self)
  rescue => e
    Rails.logger.error("Catalyst: OTP email delivery failed: #{e.message}")
  end

  def deliver_via_phone
    phone_provider = resolve_delivery_provider(Catalyst.config.otp_delivery_provider)
    if phone_provider.nil?
      Rails.logger.error("Catalyst: otp_delivery_channel is #{Catalyst.config.otp_delivery_channel} but no otp_delivery_provider configured.")
      return
    end

    phone_provider.deliver(user:, otp:, template: :otp)
  rescue => e
    Rails.logger.error("Catalyst: OTP phone delivery failed: #{e.message}")
  end

  def resolve_delivery_provider(provider)
    return provider if provider.nil? || provider.respond_to?(:deliver)
    return unless provider.is_a?(Symbol)

    Catalyst::DeliveryProviders.const_get(provider.to_s.camelize).new
  end

  def validate_otp_sent_recently
    condition = if user.present?
      {user_id: user.id}
    elsif email.present?
      {email: email}
    else
      errors.add(:base, "User or email is required")
      return errors
    end
    otp_requests = Catalyst::OtpRequest.where(condition).where("created_at >= ?", 30.seconds.ago)

    return if otp_requests.count < 5

    errors.add(:base, "You've reached the resend limit. Please wait 30 seconds before trying again.")
  end

  include Catalyst::Customisation::OtpRequest
end
