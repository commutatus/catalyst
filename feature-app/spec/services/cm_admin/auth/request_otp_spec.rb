require "rails_helper"

RSpec.describe Catalyst::Auth::RequestOtp do
  let(:user) { FactoryBot.create(:user) }

  before do
    allow(Catalyst.config).to receive(:user_lookup).and_return(->(identifier) { User.find_by(email: identifier) })
    allow(Catalyst).to receive(:send_email)
  end

  it "creates an OTP request for a known user" do
    result = described_class.call(identifier: user.email)

    expect(result[:success]).to be true
    expect(result[:user]).to eq(user)
    expect(result[:otp_request]).to be_persisted
    expect(result[:errors]).to eq([])
  end

  it "returns an error for an unknown user" do
    result = described_class.call(identifier: "missing@example.com")

    expect(result[:success]).to be false
    expect(result[:errors]).to eq(["User not found."])
  end

  it "surfaces OTP request validation errors" do
    failed_request = Catalyst::OtpRequest.new
    failed_request.errors.add(:base, "delivery failed")
    allow(user).to receive(:create_otp_request).and_return(failed_request)
    allow(Catalyst.config).to receive(:user_lookup).and_return(->(_) { user })

    result = described_class.call(identifier: user.email)

    expect(result[:success]).to be false
    expect(result[:errors]).to include("delivery failed")
  end
end
