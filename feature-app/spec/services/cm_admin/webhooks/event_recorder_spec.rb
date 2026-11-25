require "rails_helper"

RSpec.describe Catalyst::Webhooks::EventRecorder do
  let(:event) { Catalyst::WebhookEvent.create!(event_type: "Open", cm_service: :postmark) }

  def attach_payload(record)
    -> { Catalyst::Webhooks::PayloadAttachment.call(event: record, payload: {RecordType: "Open"}) }
  end

  it "attaches the payload, marks the event received and requests processing" do
    result = described_class.call(event:, attach_payload: attach_payload(event))

    expect(result[:success]).to be true
    expect(result[:should_process]).to be true
    expect(event.reload).to be_received
    expect(event.raw_payload.attached?).to be true
    expect(event.payload["RecordType"]).to eq("Open")
  end

  it "does not attach twice or reprocess an already received event" do
    described_class.call(event:, attach_payload: attach_payload(event))

    result = described_class.call(event: event.reload, attach_payload: -> { raise "should not attach" })

    expect(result[:should_process]).to be false
    expect(event.reload).to be_received
  end

  it "does not reprocess a processed event" do
    event.update!(status: :processed)

    result = described_class.call(event:, attach_payload: attach_payload(event))

    expect(result[:should_process]).to be false
    expect(event.reload).to be_processed
  end
end
