require "rails_helper"

RSpec.describe Catalyst do
  before do
    allow(Catalyst.config).to receive(:message_id_domain).and_return("ct-message-ids.example.com")
  end

  def root_id(key = "file_request-285", recipient = "kishore@example.com")
    described_class.normalize_thread_identifier(key, recipient)
  end

  it "hashes the recipient instead of embedding an email address in the message ID" do
    expect(root_id).to eq("<file_request-285-#{Digest::SHA256.hexdigest("kishore@example.com")}@ct-message-ids.example.com>")
    expect(root_id.count("@")).to eq(1)
    expect(root_id).not_to include("kishore@example.com")
  end

  it "normalizes recipient case and surrounding whitespace" do
    expect(root_id("file_request-285", " Kishore@Example.com ")).to eq(root_id)
  end

  it "keeps different recipients and records in separate threads" do
    expect(root_id("file_request-285", "other@example.com")).not_to eq(root_id)
    expect(root_id("file_request-286")).not_to eq(root_id)
  end

  it "preserves explicit message IDs" do
    expect(root_id("<custom@example.com>")).to eq("<custom@example.com>")
  end

  it "uses the same valid root for the first notification and follow-ups" do
    allow(described_class).to receive(:first_notification_sent?).with(root_id).and_return(false, true)

    expect(described_class.build_threading_headers("file_request-285", ["kishore@example.com"]))
      .to eq(message_id: root_id, references: root_id)
    expect(described_class.build_threading_headers("file_request-285", ["kishore@example.com"]))
      .to eq(in_reply_to: root_id, references: root_id)
  end
end
