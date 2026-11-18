module CmAdmin
  module OmniChannel
    # Keeps cm_message.status in sync with Twilio's message status callbacks.
    class SyncSmsStatus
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
        def apply_payload!(payload)
          message = CmMessage.find_by(provider: :twilio, provider_message_id: payload["MessageSid"])
          return unless message

          status = TWILIO_TO_MESSAGE_STATUS[payload["MessageStatus"]]
          return unless status

          result = message.apply_status!(status, error_code: payload["ErrorCode"].presence,
            failure_reason: payload["ErrorMessage"].presence)
          Broadcasts.thread_updated(message.conversation, message.channel) if result == StatusTransitionGuard::RESULT_APPLIED
          result
        end
      end
    end
  end
end
