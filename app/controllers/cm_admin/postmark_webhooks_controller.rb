module CmAdmin
  class PostmarkWebhooksController < WebhooksController
    before_action :authenticate_webhook
    before_action :validate_payload

    private

    def webhook_cm_service
      :postmark
    end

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

    def authenticate_webhook
      username = CmAdmin.config.postmark_webhook_username
      password = CmAdmin.config.postmark_webhook_password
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
      return if params[:MessageID].present? && params[:RecordType].present?

      head :bad_request
      throw :abort
    end
  end
end
