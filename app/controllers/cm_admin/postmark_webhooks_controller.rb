module CmAdmin
  class PostmarkWebhooksController < WebhooksController
    before_action :authenticate_webhook
    before_action :validate_payload

    private

    def webhook_event_id
      params[:MessageID]
    end

    def webhook_event_type
      params[:RecordType]
    end

    def webhook_eventable
      ::CmEmailLog.find_by(message_id: params[:MessageID])
    end

    def webhook_payload
      params.permit(:MessageID, :RecordType, :Recipient, :Email, :DeliveredAt, :ReceivedAt, :OpenedAt,
                    :BouncedAt, :Type, :ServerID, :MessageStream, :Tag, :Details, :FirstOpen, :Metadata).to_h
    end

    def process_webhook_inline
      ProcessPostmarkWebhookJob.perform_now(webhook_payload)
    end

    # Postmark sends separate webhooks per recipient for the same MessageID.
    # No unique constraint — each webhook is logged as a separate event.
    # Processing idempotency is handled by update_recipient_delivery_status.
    def find_existing_webhook_event
      event = ::CmWebhookEvent.create!(
        cm_service: :postmark,
        event_type: webhook_event_type,
        event_id: webhook_event_id,
        eventable: webhook_eventable,
        status: :received
      )
      event.raw_payload.attach(
        io: StringIO.new(webhook_payload.to_json),
        filename: 'payload.json',
        content_type: 'application/json'
      )
      event
    end

    def authenticate_webhook
      username = Rails.application.credentials.dig(:postmark, :webhook_username)
      password = Rails.application.credentials.dig(:postmark, :webhook_password)
      if username.blank? || password.blank?
        head :not_found
        throw :abort
      end

      authenticated = authenticate_or_request_with_http_basic do |u, p|
        ActiveSupport::SecurityUtils.secure_compare(u.to_s, username.to_s) &&
          ActiveSupport::SecurityUtils.secure_compare(p.to_s, password.to_s)
      end
      unless authenticated
        head :unauthorized
        throw :abort
      end
    end

    def validate_payload
      return if params[:RecordType].present?

      head :bad_request
      throw :abort
    end
  end
end
