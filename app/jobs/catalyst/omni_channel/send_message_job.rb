module Catalyst
  module OmniChannel
    class SendMessageJob < ApplicationJob
      queue_as :default

      def perform(message_id)
        message = Catalyst::Message.find_by(id: message_id)
        return unless message&.queued?

        # Atomic claim: only one worker may move a queued message to sending.
        # A conditional UPDATE instead of check-then-write, so concurrent
        # workers (or a retried job) cannot double-send.
        claimed = Catalyst::Message.where(id: message.id, status: :queued)
          .update_all(status: Catalyst::Message.statuses[:sending], sending_started_at: Time.current, updated_at: Time.current)
        return if claimed.zero?

        adapter_class = Catalyst::OmniChannel::ProviderRegistry.resolve(message.provider)
        adapter_class.new.send_message(message)
      rescue => e
        message&.apply_status!(:failed, error_code: e.class.name, failure_reason: e.message)
        Airbrake.notify(e, context: {message: "Omni message send failed"}) if defined?(Airbrake)
      end
    end
  end
end
