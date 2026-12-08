require "rails_helper"

RSpec.describe Catalyst::Webhooks::PayloadAttachment do
  let(:event) { Catalyst::WebhookEvent.create!(event_type: "Open") }

  it "attaches the payload as JSON" do
    described_class.call(event:, payload: {RecordType: "Open", MessageID: "msg-1"})

    expect(event.raw_payload.attached?).to be true
    expect(event.payload["RecordType"]).to eq("Open")
    expect(event.payload["MessageID"]).to eq("msg-1")
  end

  it "does not attach when a payload is already present" do
    described_class.call(event:, payload: {RecordType: "Open"})
    blob = event.raw_payload.blob

    described_class.call(event: event.reload, payload: {RecordType: "Click"})

    expect(event.reload.raw_payload.blob.id).to eq(blob.id)
    expect(event.payload["RecordType"]).to eq("Open")
  end
end
