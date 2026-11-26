module Catalyst
  module Webhooks
    class Postmark
      PERMITTED_PAYLOAD_KEYS = %i[
        MessageID RecordType Recipient Email DeliveredAt ReceivedAt OpenedAt
        BouncedAt Type ServerID MessageStream Tag Details FirstOpen
        OriginalLink ClickLocation UserAgent Platform
      ].freeze
      PERMITTED_PAYLOAD_NESTED_KEYS = {Metadata: {}, Client: {}, OS: {}, Geo: {}}.freeze

      def initialize(params)
        @params = params
      end

      def payload
        @payload ||= params.permit(*PERMITTED_PAYLOAD_KEYS, PERMITTED_PAYLOAD_NESTED_KEYS).to_h
      end

      def valid_payload?
        params[:RecordType].present?
      end

      def credentials_configured?
        webhook_username.present? && webhook_password.present?
      end

      def authenticated?(username, password)
        ActiveSupport::SecurityUtils.secure_compare(username.to_s, webhook_username.to_s) &&
          ActiveSupport::SecurityUtils.secure_compare(password.to_s, webhook_password.to_s)
      end

      def event_id
        params[:MessageID]
      end

      def event_type
        params[:RecordType]
      end

      def original_link
        params[:OriginalLink].presence
      end

      def eventable
        @eventable ||= ::Catalyst::EmailLog.find_by(message_id: params[:MessageID])
      end

      def recipient(email_log = eventable)
        return if email_log.blank?

        ::Catalyst::WebhookEvent.resolve_recipient(email_log, params)
      end

      # Postmark sends separate webhooks per recipient for the same MessageID,
      # so events are not deduped by MessageID alone. Identical redeliveries
      # (same message, type, recipient and event timestamp) resolve to the
      # original event so replayed webhooks don't double-count opens and clicks.
      def find_existing_event(eventable: self.eventable)
        return if eventable.blank?

        email = ::Catalyst::WebhookEvent.recipient_email_from(params)
        timestamp = event_timestamp
        return if email.blank? || timestamp.blank?

        events = eventable.cm_webhook_events.where(event_type:)
        events = events.where(event_id:) if event_id.present?
        events.find do |event|
          event.recipient_email == email && event_timestamp(event.payload) == timestamp
        end
      end

      def create_event(eventable:, recipient:)
        ::Catalyst::WebhookEvent.create!(
          cm_service: :postmark,
          event_type:,
          event_id:,
          eventable:,
          recipient:,
          original_link:,
          status: :created
        )
      end

      def event_timestamp(payload = params)
        payload["ReceivedAt"] || payload["DeliveredAt"] || payload["BouncedAt"] || payload["OpenedAt"]
      end

      private

      attr_reader :params

      def webhook_username
        Rails.application.credentials.dig(:postmark, :webhook_username)
      end

      def webhook_password
        Rails.application.credentials.dig(:postmark, :webhook_password)
      end
    end
  end
end
