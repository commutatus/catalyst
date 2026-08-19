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
      send_otp
    elsif email.present?
      send_otp_email
    end
  rescue StandardError => e
    Rails.logger.error("CmAdmin: OTP delivery failed: #{e.message}")
    Airbrake.notify(e) if defined?(Airbrake)
    update_column(:status, :cancelled)
  end

  def self.delivery_channel_for(identifier)
    return CmAdmin.config.otp_delivery_channel unless CmAdmin.config.otp_delivery_channel == :phone_and_email
    return :phone if identifier.blank?

    identifier.to_s.include?('@') ? :email : :phone
  end

  private

  def send_otp
    channel = (delivery_channel || CmAdmin.config.otp_delivery_channel || :email).to_sym

    case channel
    when :phone
      deliver_via_phone
    when :phone_and_email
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
    CmAdmin::DeliveryProviders::Email.new.deliver(user:, otp:)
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
