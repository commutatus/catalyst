class ProcessWebhookEventJob < ApplicationJob
  # Only omni-channel events re-raise from process! (see Catalyst::WebhookEvent#process!),
  # e.g. a Twilio status callback that arrives before the send job saved the
  # SID. The block stops ActiveJob from handing the error to the queue
  # backend after the last attempt, which would retry it again (Sidekiq).
  retry_on StandardError, wait: :polynomially_longer, attempts: 5 do |job, error|
    Catalyst.report_error(error, message: "Webhook event processing gave up", webhook_event_id: job.arguments.first)
  end

  def perform(webhook_event_id)
    event = ::Catalyst::WebhookEvent.find_by(id: webhook_event_id)
    event&.process!
  end
end
