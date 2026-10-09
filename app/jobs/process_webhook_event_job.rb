class ProcessWebhookEventJob < ApplicationJob
  def perform(webhook_event_id)
    event = ::CmWebhookEvent.find_by(id: webhook_event_id)
    event&.process!
  end
end
