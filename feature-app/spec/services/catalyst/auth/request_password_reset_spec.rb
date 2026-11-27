require "rails_helper"

RSpec.describe Catalyst::Auth::RequestPasswordReset do
  let(:user) { FactoryBot.create(:user) }

  before do
    allow(Catalyst.config).to receive(:user_lookup).and_return(->(identifier) { User.find_by(email: identifier) })
  end

  it "issues a reset token for an eligible user" do
    result = described_class.call(identifier: user.email)

    expect(result[:success]).to be true
    expect(result[:reason]).to eq(:issued)
    expect(result[:user]).to eq(user)
    expect(user.reload.reset_password_token).to be_present
    expect(user.reset_password_sent_at).to be_present
  end

  it "returns not_found for an unknown identifier" do
    result = described_class.call(identifier: "missing@example.com")

    expect(result[:success]).to be false
    expect(result[:reason]).to eq(:not_found)
  end

  it "returns not_found when the user cannot access the admin panel" do
    ineligible = FactoryBot.create(:user)
    allow(ineligible).to receive(:can_access_admin_panel?).and_return(false)
    allow(Catalyst.config).to receive(:user_lookup).and_return(->(_) { ineligible })

    result = described_class.call(identifier: ineligible.email)

    expect(result[:reason]).to eq(:not_found)
    expect(ineligible.reload.reset_password_token).to be_nil
  end

  it "throttles repeated requests within five minutes" do
    user.update_columns(reset_password_token: "existing-token", reset_password_sent_at: 1.minute.ago)

    result = described_class.call(identifier: user.email)

    expect(result[:reason]).to eq(:throttled)
    expect(user.reload.reset_password_token).to eq("existing-token")
  end
end
