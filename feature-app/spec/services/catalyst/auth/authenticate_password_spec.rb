require "rails_helper"

RSpec.describe Catalyst::Auth::AuthenticatePassword do
  let(:user) { FactoryBot.create(:user, password: "ValidPass1!", password_confirmation: "ValidPass1!") }

  before do
    allow(Catalyst.config).to receive(:user_lookup).and_return(->(identifier) { User.find_by(email: identifier) })
  end

  it "authenticates with valid credentials" do
    result = described_class.call(identifier: user.email, password: "ValidPass1!")

    expect(result).to eq(success: true, user:, errors: [])
  end

  it "rejects an invalid password" do
    result = described_class.call(identifier: user.email, password: "wrong")

    expect(result[:success]).to be false
    expect(result[:user]).to be_nil
    expect(result[:errors]).to eq(["Invalid password"])
  end

  it "rejects an unknown identifier" do
    result = described_class.call(identifier: "missing@example.com", password: "whatever")

    expect(result[:success]).to be false
    expect(result[:errors]).to eq(["Invalid password"])
  end

  it "rejects a user without admin access" do
    user
    allow_any_instance_of(User).to receive(:can_access_admin_panel?).and_return(false)

    result = described_class.call(identifier: user.email, password: "ValidPass1!")

    expect(result).to eq(success: false, user: nil, errors: ["Invalid password"])
  end
end
