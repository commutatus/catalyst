require "rails_helper"

RSpec.describe "Catalyst::Customisation concerns" do
  it "keeps the legacy concern constants as aliases" do
    expect(Catalyst::WebhookEventHandler).to eq(Catalyst::Customisation::WebhookEvent)
    expect(Catalyst::CommentNotifiable).to eq(Catalyst::Customisation::Comment)
  end

  it "defines no-op hooks by default" do
    expect(Catalyst::OtpRequest.new.after_verified).to be_nil
    expect(Catalyst::EmailLog.new.after_recipient_status_update(email: "a@example.com", new_status: "delivered")).to be_nil
  end
end
