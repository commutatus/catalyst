module Catalyst
  module Webhooks
    class PayloadAttachment
      def self.call(event:, payload:)
        return if event.raw_payload.attached?

        event.raw_payload.attach(
          io: StringIO.new(payload.to_json),
          filename: "payload.json",
          content_type: "application/json"
        )
      end
    end
  end
end
