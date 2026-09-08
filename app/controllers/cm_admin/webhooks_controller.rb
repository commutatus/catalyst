module CmAdmin
  class WebhooksController < ActionController::Base
    skip_forgery_protection

    def create
      log_webhook
      process_webhook_event
      head :ok
    rescue StandardError => e
      Rails.logger.error("Webhook processing failed: #{e.class} #{e.message}")
      Airbrake.notify(e, context: { message: 'Webhook processing failed' }) if defined?(Airbrake)
      head :internal_server_error
    end

    private

    def log_webhook
      return unless CmAdmin.config.enable_webhook_logging

      @webhook_event = find_existing_webhook_event
      return if @webhook_event

      @webhook_event = ::CmWebhookEvent.create!(
        cm_service: webhook_cm_service,
        host_service: webhook_host_service,
        event_type: webhook_event_type,
        payload: webhook_payload,
        event_id: webhook_event_id,
        eventable: webhook_eventable,
        status: :received
      )
    rescue ActiveRecord::RecordNotUnique
      @webhook_event = find_existing_webhook_event
    end

    def process_webhook_event
      return unless @webhook_event
      return unless @webhook_event.cm_service.present?

      ProcessWebhookEventJob.perform_later(@webhook_event.id)
    end

    # Override in subclass to find an existing webhook event instead of creating
    # a new one. Used by host apps that pre-create events before calling external
    # services (e.g. embedding event.id in the callback URL).
    # Returns CmWebhookEvent or nil.
    def find_existing_webhook_event
      nil
    end

    # Override in subclass for gem-managed services (e.g. :postmark)
    def webhook_cm_service
      nil
    end

    # Override in subclass for host-app services (e.g. :chatgpt, :gemini_batch)
    def webhook_host_service
      nil
    end

    def webhook_event_type
      params[:event_type]
    end

    def webhook_payload
      params.permit!.to_h
    end

    def webhook_event_id
      nil
    end

    def webhook_eventable
      nil
    end
  end
end
