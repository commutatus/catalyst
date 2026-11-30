module Catalyst
  module Webhooks
    class EventRecorder
      def self.call(event:, attach_payload: nil)
        new(event:, attach_payload:).call
      end

      def initialize(event:, attach_payload: nil)
        @event = event
        @attach_payload = attach_payload
      end

      def call
        attach_payload.call if attach_payload && !event.raw_payload.attached?
        return result(false) if event.received? || event.processed?

        event.update!(status: :received)
        result(true)
      end

      private

      attr_reader :event, :attach_payload

      def result(should_process)
        {success: true, event:, should_process:, errors: []}
      end
    end
  end
end
