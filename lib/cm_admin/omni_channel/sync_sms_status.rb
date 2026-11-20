module CmAdmin
  module OmniChannel
    # Keeps ct_message.status in sync with Twilio's message status callbacks.
    class SyncSmsStatus
      class MessageNotFoundError < StandardError; end

      TWILIO_TO_MESSAGE_STATUS = {
        "queued" => "queued",
        "accepted" => "queued",
        "scheduled" => "queued",
        "sent" => "sent",
        "delivered" => "delivered",
        "read" => "read",
        "undelivered" => "failed",
        "failed" => "failed",
        "canceled" => "failed"
      }.freeze

      class << self
        # Conversations delivery receipts arrive on on-message-updated and do
        # not use the SMS "MessageStatus" key, so the status is read from the
        # first recognised source in the payload.
        def status_from_payload(payload)
          raw = %w[MessageStatus Status Delivery].filter_map { |key| payload[key].presence }.first
          raw ||= delivery_state_from_json(payload["MessageDelivery"])
          TWILIO_TO_MESSAGE_STATUS.key?(raw) ? raw : nil
        end

        def apply_payload!(payload)
          message = CtMessage.find_by(provider: :twilio, provider_message_id: payload["MessageSid"])
          # A status callback can arrive before the send job has saved the
          # provider SID. Raise so the webhook event retries (or the provider
          # re-delivers) instead of silently dropping the transition.
          raise MessageNotFoundError, "No omni message for Twilio SID #{payload["MessageSid"]}" if message.blank?

          status = TWILIO_TO_MESSAGE_STATUS[status_from_payload(payload)]
          return unless status

          result = message.apply_status!(status, error_code: payload["ErrorCode"].presence,
            failure_reason: payload["ErrorMessage"].presence)
          Broadcasts.thread_updated(message.conversation, message.channel) if result == StatusTransitionGuard::RESULT_APPLIED
          result
        end

        private

        def delivery_state_from_json(raw)
          parsed = JSON.parse(raw.to_s)
          parsed["state"].presence if parsed.is_a?(Hash)
        rescue JSON::ParserError
          nil
        end
      end
    end
  end
end
