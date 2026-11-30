module Catalyst
  module OmniChannel
    # Keeps ct_message.status in sync with the authoritative Catalyst::EmailLog.
    class SyncEmailStatus
      LOG_TO_MESSAGE_STATUS = {
        "processing" => "sent",
        "success" => "delivered",
        "partial_success" => "delivered",
        "failed" => "failed"
      }.freeze

      class << self
        def sync!(message, email_log)
          status = LOG_TO_MESSAGE_STATUS[email_log.status]
          return unless status

          result = message.apply_status!(status, error_code: email_log.error_code, failure_reason: email_log.failure_reason)
          Broadcasts.thread_updated(message.conversation, message.channel) if result == StatusTransitionGuard::RESULT_APPLIED
          result
        end
      end
    end
  end
end
