require "rails_helper"

RSpec.describe Catalyst::Auth::ValidatePasswordResetToken do
  let(:user) { FactoryBot.create(:user) }

  def call(token)
    described_class.call(token:, resource_class: User)
  end

  it "returns valid for a recent token" do
    user.update_columns(reset_password_token: "valid-token", reset_password_sent_at: 5.minutes.ago)

    result = call("valid-token")

    expect(result[:success]).to be true
    expect(result[:reason]).to eq(:valid)
    expect(result[:user]).to eq(user)
  end

  it "returns invalid for an unknown token" do
    result = call("missing-token")

    expect(result[:success]).to be false
    expect(result[:reason]).to eq(:invalid)
  end

  it "returns invalid for a blank token" do
    expect(call(nil)[:reason]).to eq(:invalid)
    expect(call("")[:reason]).to eq(:invalid)
  end

  it "returns expired for a token older than 30 minutes" do
    user.update_columns(reset_password_token: "expired-token", reset_password_sent_at: 31.minutes.ago)

    expect(call("expired-token")[:reason]).to eq(:expired)
  end

  it "returns expired when the sent timestamp is missing" do
    user.update_columns(reset_password_token: "no-date-token", reset_password_sent_at: nil)

    expect(call("no-date-token")[:reason]).to eq(:expired)
  end
end
