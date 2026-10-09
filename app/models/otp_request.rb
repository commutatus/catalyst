class OtpRequest < ApplicationRecord
  belongs_to :user, class_name: CmAdmin.config.user_class.to_s, optional: true
  OTP_EXPIRY_IN_MINUTES = 15

  enum :status, { created: 0, verified: 1, resent: 2, time_out: 3, cancelled: 4 }
  enum :delivery_channel, { email: 0, phone: 1 }

  after_create :deliver_otp

  validate :validate_otp_sent_recently, on: :create

  scope :timed_out, -> { where(status: :created).where('created_at < ?', OTP_EXPIRY_IN_MINUTES.minutes.ago) }
  scope :active, -> { where(status: :created).where('created_at > ?', OTP_EXPIRY_IN_MINUTES.minutes.ago) }

  def deliver_otp
    send_otp
  rescue StandardError => e
    Rails.logger.error("CmAdmin: OTP delivery failed: #{e.message}")
    Airbrake.notify(e) if defined?(Airbrake)
    update_column(:status, :cancelled)
  end

  def self.delivery_channel_for(identifier)
    return CmAdmin.config.otp_delivery_channel unless CmAdmin.config.otp_delivery_channel == :phone_or_email
    return :phone if identifier.blank?

    identifier.to_s.include?('@') ? :email : :phone
  end

  def self.generate!(email:, delivery_channel: :email)
    user = CmAdmin.config.user_class.find_by(email: email)
    conditions = user.present? ? { user_id: user.id } : { email: }
    otp_requests = where(conditions)
    otp = rand(100_000..999_999)

    transaction do
      otp_requests.timed_out.update_all(status: :time_out, expired_at: DateTime.now)
      otp_requests.active.update_all(status: :cancelled, expired_at: DateTime.now)

      create!(otp:, status: :created, delivery_channel:, **conditions)
    end
  end

  def self.verify?(email:, otp:)
    return false if email.blank? || otp.blank?

    user = CmAdmin.config.user_class.find_by(email: email)
    conditions = user.present? ? { user_id: user.id } : { email: }

    otp_requests = where(conditions)
    otp_requests.timed_out.update_all(status: :time_out, expired_at: DateTime.now)

    active_otp = otp_requests.active.last
    return false unless active_otp.present? && active_otp.otp.to_s == otp

    verified = otp_requests.active.where(id: active_otp.id, status: :created)
                           .update_all(status: :verified, verified_at: DateTime.now)
    return false unless verified == 1

    otp_requests.active.update_all(status: :cancelled, expired_at: DateTime.now)
    true
  end

  private

  def send_otp
    channel = (delivery_channel || CmAdmin.config.otp_delivery_channel || :email).to_sym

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

  def send_otp_email
    project_name = Rails.configuration.x.project_settings.name
    CmAdmin.send_email(
      to: email,
      subject: "#{otp} is your OTP for #{project_name}",
      partial_file_path: 'cm_admin/mailers/otp/otp_email',
      partial_locals: { otp: otp, project_name: project_name }
    )
  end

  def deliver_via_email
    CmAdmin::DeliveryProviders::Email.new.deliver(email: email.presence || user&.email, otp: otp)
  rescue StandardError => e
    Rails.logger.error("CmAdmin: OTP email delivery failed: #{e.message}")
  end

  def deliver_via_phone
    phone_provider = resolve_delivery_provider(CmAdmin.config.otp_delivery_provider)
    if phone_provider.nil?
      Rails.logger.error("CmAdmin: otp_delivery_channel is #{CmAdmin.config.otp_delivery_channel} but no otp_delivery_provider configured.")
      return
    end

    phone_provider.deliver(user:, otp:, template: :otp)
  rescue StandardError => e
    Rails.logger.error("CmAdmin: OTP phone delivery failed: #{e.message}")
  end

  def resolve_delivery_provider(provider)
    return provider if provider.nil? || provider.respond_to?(:deliver)
    return unless provider.is_a?(Symbol)

    CmAdmin::DeliveryProviders.const_get(provider.to_s.camelize).new
  end

  def validate_otp_sent_recently
    condition = if user.present?
                  { user_id: user.id }
                elsif email.present?
                  { email: email }
                else
                  errors.add(:base, "User or email is required")
                  return errors
                end
    otp_requests = OtpRequest.where(condition).where('created_at >= ?', 30.seconds.ago)

    return if otp_requests.count < 5

    errors.add(:base, "You've reached the resend limit. Please wait 30 seconds before trying again.")
  end
end
