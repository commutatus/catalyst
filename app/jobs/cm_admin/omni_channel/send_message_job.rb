module CmAdmin
  module OmniChannel
    class SendMessageJob < ApplicationJob
      queue_as :default

      def perform(message_id)
        message = CmMessage.find_by(id: message_id)
        return unless message&.queued?

        adapter_class = CmAdmin::OmniChannel::ProviderRegistry.resolve(message.provider)
        adapter_class.new.send_message(message)
      rescue => e
        message.apply_status!(:failed, error_code: e.class.name, failure_reason: e.message)
        Airbrake.notify(e, context: {message: "Omni message send failed"}) if defined?(Airbrake)
      end
    end
  end
end
