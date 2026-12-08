class ProcessWebhookEventJob < ApplicationJob
  def perform(webhook_event_id)
    event = ::Catalyst::WebhookEvent.find_by(id: webhook_event_id)
    event&.process!
  end
end
