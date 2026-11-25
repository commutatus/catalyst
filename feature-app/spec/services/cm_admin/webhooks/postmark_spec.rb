require "rails_helper"

RSpec.describe Catalyst::Webhooks::Postmark do
  let(:params) do
    ActionController::Parameters.new(
      MessageID: "msg-1",
      RecordType: "Open",
      Recipient: "user@example.com",
      Email: "user@example.com",
      ReceivedAt: "2024-01-01T00:00:00Z",
      DeliveredAt: "2024-01-01T00:00:00Z",
      OpenedAt: "2024-01-01T00:05:00Z",
      OriginalLink: "https://example.com",
      Metadata: {foo: "bar"},
      IgnoredField: "nope"
    )
  end
  let(:service) { described_class.new(params) }
  let(:user) { FactoryBot.create(:user, email: "user@example.com") }
  let!(:email_log) { Catalyst::EmailLog.create!(message_id: "msg-1", subject: "Hi", record: user) }

  it "permits only the expected payload keys" do
    expect(service.payload["MessageID"]).to eq("msg-1")
    expect(service.payload["Metadata"]).to eq({"foo" => "bar"})
    expect(service.payload).not_to have_key("IgnoredField")
  end

  it "validates the RecordType payload" do
    expect(service.valid_payload?).to be true
    expect(described_class.new(ActionController::Parameters.new({})).valid_payload?).to be false
  end

  it "exposes the event id, type, link and timestamp" do
    expect(service.event_id).to eq("msg-1")
    expect(service.event_type).to eq("Open")
    expect(service.original_link).to eq("https://example.com")
    expect(service.event_timestamp).to eq("2024-01-01T00:00:00Z")
  end

  describe "credentials" do
    before do
      allow(Rails.application.credentials).to receive(:dig).and_call_original
      allow(Rails.application.credentials).to receive(:dig).with(:postmark, :webhook_username).and_return("postmark-user")
      allow(Rails.application.credentials).to receive(:dig).with(:postmark, :webhook_password).and_return("postmark-pass")
    end

    it "reports configured credentials and authenticates matches" do
      expect(service.credentials_configured?).to be true
      expect(service.authenticated?("postmark-user", "postmark-pass")).to be true
      expect(service.authenticated?("postmark-user", "wrong")).to be false
    end

    it "reports missing credentials" do
      allow(Rails.application.credentials).to receive(:dig).with(:postmark, :webhook_password).and_return(nil)

      expect(service.credentials_configured?).to be false
    end
  end

  it "finds the eventable email log by message id" do
    expect(service.eventable).to eq(email_log)
  end

  it "resolves the recipient from the email log record" do
    expect(service.recipient(email_log)).to eq(user)
  end

  it "returns nil recipient without an email log" do
    expect(service.recipient(nil)).to be_nil
  end

  def attach_event_payload(event, payload)
    event.raw_payload.attach(
      io: StringIO.new(payload.to_json),
      filename: "payload.json",
      content_type: "application/json"
    )
  end

  it "finds an existing event for an identical redelivery" do
    existing = Catalyst::WebhookEvent.create!(
      cm_service: :postmark, event_type: "Open", event_id: "msg-1",
      eventable: email_log, status: :processed
    )
    attach_event_payload(existing, {
      RecordType: "Open", MessageID: "msg-1",
      Recipient: "user@example.com", ReceivedAt: "2024-01-01T00:00:00Z"
    })

    expect(service.find_existing_event(eventable: email_log)).to eq(existing)
  end

  it "does not match events for a different recipient" do
    existing = Catalyst::WebhookEvent.create!(
      cm_service: :postmark, event_type: "Open", event_id: "msg-1",
      eventable: email_log, status: :processed
    )
    attach_event_payload(existing, {
      RecordType: "Open", MessageID: "msg-1",
      Recipient: "other@example.com", ReceivedAt: "2024-01-01T00:00:00Z"
    })

    expect(service.find_existing_event(eventable: email_log)).to be_nil
  end

  it "does not match events with a different timestamp" do
    existing = Catalyst::WebhookEvent.create!(
      cm_service: :postmark, event_type: "Open", event_id: "msg-1",
      eventable: email_log, status: :processed
    )
    attach_event_payload(existing, {
      RecordType: "Open", MessageID: "msg-1",
      Recipient: "user@example.com", ReceivedAt: "2024-01-02T00:00:00Z"
    })

    expect(service.find_existing_event(eventable: email_log)).to be_nil
  end

  it "creates a postmark webhook event with the resolved attributes" do
    allow(::Catalyst::WebhookEvent).to receive(:create!).and_return(:created_event)

    result = service.create_event(eventable: email_log, recipient: user)

    expect(result).to eq(:created_event)
    expect(::Catalyst::WebhookEvent).to have_received(:create!).with(
      hash_including(
        cm_service: :postmark,
        event_type: "Open",
        event_id: "msg-1",
        eventable: email_log,
        recipient: user,
        original_link: "https://example.com",
        status: :created
      )
    )
  end
end
