module Catalyst
  module Webhooks
    class Processor
      def self.call(event:)
        new(event:).call
      end

      def initialize(event:)
        @event = event
      end

      def call
        return result(false) if event.nil? || event.log_only?

        ::ProcessWebhookEventJob.perform_later(event.id)
        result(true)
      end

      private

      attr_reader :event

      def result(enqueued)
        {success: true, enqueued:, errors: []}
      end
    end
  end
end
