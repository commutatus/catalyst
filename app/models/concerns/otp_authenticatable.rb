module OtpAuthenticatable
  extend ActiveSupport::Concern

  class_methods do
    def create_otp_request_for_email(email)
      otp = rand(100_000..999_999)
      otp_request = Catalyst::OtpRequest.new(email: email, otp:, status: :created)
      if otp_request.save
        Catalyst::OtpRequest.where.not(id: otp_request.id).where(email: email).timed_out
          .update_all(status: :time_out, expired_at: DateTime.now)
        Catalyst::OtpRequest.where.not(id: otp_request.id).where(email: email).active
          .update_all(status: :cancelled, expired_at: DateTime.now)
      end
      otp_request
    end
  end

  def create_otp_request(previous_otp_status = :cancelled, delivery_channel: nil)
    otp = rand(100_000..999_999)
    otp_request = otp_requests.new(otp:, status: :created, delivery_channel: delivery_channel)
    if otp_request.save
      otp_requests.where.not(id: otp_request.id).timed_out.update_all(status: :time_out, expired_at: DateTime.now)
      otp_requests.where.not(id: otp_request.id).active.update_all(status: previous_otp_status, expired_at: DateTime.now)
    end
    otp_request
  end

  def verify_otp?(otp)
    otp_requests.timed_out.update_all(status: :time_out, expired_at: DateTime.now)
    active_otp = otp_requests.active.last
    return false unless active_otp.present? && active_otp.otp.to_s == otp

    active_otp.update!(status: :verified, verified_at: DateTime.now)
    otp_requests.active.update_all(status: :cancelled, expired_at: DateTime.now) if otp_requests.active.present?
    true
  end

  def verify_otp_with_email?(email, otp)
    Catalyst::OtpRequest.timed_out.update_all(status: :time_out, expired_at: DateTime.now)
    active_otp = Catalyst::OtpRequest.active.where(email: email).last
    return false unless active_otp.present? && active_otp.otp.to_s == otp

    active_otp.update!(status: :verified, verified_at: DateTime.now)
    Catalyst::OtpRequest.active.where(email: email).update_all(status: :cancelled, expired_at: DateTime.now)
    true
  end
end
