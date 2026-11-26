require "rails_helper"

RSpec.describe Catalyst::Webhooks::Processor do
  it "enqueues the processing job for processable events" do
    event = Catalyst::WebhookEvent.create!(event_type: "Open", cm_service: :postmark)
    expect(ProcessWebhookEventJob).to receive(:perform_later).with(event.id)

    result = described_class.call(event:)

    expect(result[:success]).to be true
    expect(result[:enqueued]).to be true
  end

  it "skips log-only events" do
    event = Catalyst::WebhookEvent.create!(event_type: "Open")
    expect(ProcessWebhookEventJob).not_to receive(:perform_later)

    result = described_class.call(event:)

    expect(result[:enqueued]).to be false
  end

  it "handles a missing event" do
    expect(ProcessWebhookEventJob).not_to receive(:perform_later)

    expect(described_class.call(event: nil)[:enqueued]).to be false
  end
end
