module Catalyst
  # Helpers for Catalyst::WebhooksController subclasses: call a verify_* method
  # from authenticate_webhook to reject forged requests with 401, and
  # authenticated deliveries that were already handled are skipped.
  module WebhookAuthentication
    extend ActiveSupport::Concern

    SIGNATURE_TOLERANCE = 5.minutes
    REPLAY_WINDOW = 10.minutes

    private

    def verify_basic_auth!(username:, password:)
      return reject_webhook("the configured username or password is blank") if username.blank? || password.blank?

      authenticated = authenticate_with_http_basic do |given_username, given_password|
        ActiveSupport::SecurityUtils.secure_compare(given_username.to_s, username.to_s) &
          ActiveSupport::SecurityUtils.secure_compare(given_password.to_s, password.to_s)
      end
      reject_webhook("invalid basic auth credentials") unless authenticated
    end

    # timestamp: Unix seconds. Its default is false rather than nil so that a
    # missing timestamp header is rejected instead of skipping the check.
    # payload: the string the provider signs. Defaults to the raw body, or
    # "<timestamp>.<raw body>" when a timestamp is given.
    def verify_hmac_signature!(secret:, signature:, timestamp: false, payload: nil, tolerance: SIGNATURE_TOLERANCE,
      algorithm: "sha256", encoding: :hex)
      return reject_webhook("the configured signing secret is blank") if secret.blank?
      return reject_webhook("the timestamp is missing or too old") unless timestamp == false || recent_timestamp?(timestamp, tolerance)

      payload ||= (timestamp == false) ? request.raw_post : "#{timestamp}.#{request.raw_post}"
      expected = hmac_signature(secret, payload, algorithm, encoding)
      given = signature.to_s.delete_prefix("#{algorithm}=")
      return reject_webhook("invalid signature") unless ActiveSupport::SecurityUtils.secure_compare(given, expected)

      @verified_webhook_signature = expected
      # A timestamp is valid for the tolerance on both sides of the current time.
      @verified_webhook_window = tolerance * 2 unless timestamp == false
    end

    # Override in subclass to identify a delivery by something other than its
    # HMAC signature (e.g. webhook_event_id). Return nil to skip the check.
    def webhook_replay_key
      @verified_webhook_signature
    end

    # Override in subclass to change how long a delivery is remembered.
    def webhook_replay_window
      @verified_webhook_window || REPLAY_WINDOW
    end

    def with_replay_protection
      key = webhook_replay_key
      return yield if key.blank?

      cache_key = "catalyst/webhooks/#{controller_path}/#{Digest::SHA256.hexdigest(key.to_s)}"
      # write returns false when the key exists, and nil when the cache is
      # unreachable: an outage must not drop genuine webhooks.
      return if Rails.cache.write(cache_key, true, unless_exist: true, expires_in: webhook_replay_window) == false

      begin
        yield
        completed = true
      ensure
        # Forget failed deliveries so the provider's retry is processed.
        Rails.cache.delete(cache_key) unless completed
      end
    end

    def recent_timestamp?(timestamp, tolerance)
      seconds = Integer(timestamp.to_s, 10, exception: false)
      seconds.present? && (Time.current.to_i - seconds).abs <= tolerance.to_i
    end

    def hmac_signature(secret, payload, algorithm, encoding)
      case encoding
      when :hex then OpenSSL::HMAC.hexdigest(algorithm, secret, payload)
      when :base64 then Base64.strict_encode64(OpenSSL::HMAC.digest(algorithm, secret, payload))
      else raise ArgumentError, "encoding must be :hex or :base64, got #{encoding.inspect}"
      end
    end

    def reject_webhook(reason)
      Rails.logger.warn("#{self.class.name} rejected a webhook: #{reason}")
      head :unauthorized
    end
  end
end
