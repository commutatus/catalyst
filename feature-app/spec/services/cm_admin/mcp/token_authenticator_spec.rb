require "rails_helper"

RSpec.describe CmAdmin::Mcp::TokenAuthenticator do
  let(:user) { FactoryBot.create(:user) }

  it "authenticates a valid PAT" do
    api_token = FactoryBot.create(:api_token, user:)

    result = described_class.call(token: api_token.token)

    expect(result[:success]).to be true
    expect(result[:api_token]).to eq(api_token)
    expect(result[:errors]).to eq([])
  end

  it "accepts PATs without an expiry" do
    api_token = FactoryBot.create(:api_token, user:)
    api_token.update_column(:expires_at, nil)

    expect(described_class.call(token: api_token.token)[:success]).to be true
  end

  it "rejects blank tokens" do
    expect(described_class.call(token: nil)[:success]).to be false
    expect(described_class.call(token: "")[:errors]).to eq(["Invalid or expired token"])
  end

  it "rejects unknown tokens" do
    expect(described_class.call(token: "missing-token")[:success]).to be false
  end

  it "rejects expired PATs" do
    api_token = FactoryBot.create(:api_token, user:, expires_at: 1.day.ago)

    expect(described_class.call(token: api_token.token)[:success]).to be false
  end

  it "ignores non-PAT tokens" do
    api_token = FactoryBot.create(:api_token, user:)
    api_token.update_column(:token_type, ApiToken.token_types[:access])

    expect(described_class.call(token: api_token.token)[:success]).to be false
  end
end
