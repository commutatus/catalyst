class ProcessWebhookEventJob < ApplicationJob
  retry_on StandardError, wait: :polynomially_longer, attempts: 5

  def perform(webhook_event_id)
    event = ::Catalyst::WebhookEvent.find_by(id: webhook_event_id)
    event&.process!
  end
end
