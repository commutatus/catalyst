module CmAdmin
  class PostmarkWebhooksController < WebhooksController
    before_action :validate_payload

    private

    def authenticate_webhook
      username = Rails.application.credentials.dig(:postmark, :webhook_username)
      password = Rails.application.credentials.dig(:postmark, :webhook_password)
      if username.blank? || password.blank?
        head :not_found
        throw :abort
      end

      authenticate_or_request_with_http_basic do |u, p|
        ActiveSupport::SecurityUtils.secure_compare(u.to_s, username.to_s) &&
          ActiveSupport::SecurityUtils.secure_compare(p.to_s, password.to_s)
      end
    end

    def validate_payload
      return if params[:RecordType].present?

      head :bad_request
      throw :abort
    end

    def process_webhook
      if CmAdmin.config.enable_webhook_processing
        super
      else
        PostmarkWebhookService.process(webhook_payload)
      end
    end

    def webhook_event_id
      params[:MessageID]
    end

    def webhook_event_type
      params[:RecordType]
    end

    def webhook_eventable
      @webhook_eventable ||= ::CmEmailLog.find_by(message_id: params[:MessageID])
    end

    def webhook_recipient
      log = webhook_eventable
      return if log.blank?

      email = ::CmWebhookEvent.recipient_email_from(params)
      return if email.blank?

      record = log.record
      return unless record.respond_to?(:email) && record.email.to_s.downcase == email

      record
    end

    def webhook_payload
      params.permit(:MessageID, :RecordType, :Recipient, :Email, :DeliveredAt, :ReceivedAt, :OpenedAt,
                    :BouncedAt, :Type, :ServerID, :MessageStream, :Tag, :Details, :FirstOpen,
                    :OriginalLink, :ClickLocation, :UserAgent, :Platform,
                    Metadata: {}, Client: {}, OS: {}, Geo: {}).to_h
    end

    # Postmark sends separate webhooks per recipient for the same MessageID,
    # so events are not deduped by MessageID alone. Identical redeliveries
    # (same message, type, recipient and event timestamp) resolve to the
    # original event so replayed webhooks don't double-count opens and clicks.
    def find_existing_webhook_event
      log = webhook_eventable
      return if log.blank?

      email = ::CmWebhookEvent.recipient_email_from(params)
      timestamp = webhook_event_timestamp
      return if email.blank? || timestamp.blank?

      events = log.cm_webhook_events.where(event_type: webhook_event_type)
      events = events.where(event_id: webhook_event_id) if webhook_event_id.present?
      events.find do |event|
        event.recipient_email == email && webhook_event_timestamp(event.payload) == timestamp
      end
    end

    def webhook_event_timestamp(payload = params)
      payload['ReceivedAt'] || payload['DeliveredAt'] || payload['BouncedAt'] || payload['OpenedAt']
    end

    def create_webhook_event
      ::CmWebhookEvent.create!(
        cm_service: :postmark,
        event_type: webhook_event_type,
        event_id: webhook_event_id,
        eventable: webhook_eventable,
        recipient: webhook_recipient,
        original_link: params[:OriginalLink].presence,
        status: :created
      )
    end
  end
end
