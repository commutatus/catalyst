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
    5.times { |index| user.otp_requests.create!(otp: "12345#{index}", status: :created) }

    result = described_class.call(identifier: user.email)

    expect(result[:success]).to be false
    expect(result[:otp_request]).not_to be_persisted
    expect(result[:errors]).to include("You've reached the resend limit. Please wait 30 seconds before trying again.")
  end

  it "treats a user without admin access as unknown and creates no OTP" do
    user
    allow_any_instance_of(User).to receive(:can_access_admin_panel?).and_return(false)

    result = nil
    expect { result = described_class.call(identifier: user.email) }.not_to change(Catalyst::OtpRequest, :count)

    expect(result[:success]).to be false
    expect(result[:errors]).to eq(["User not found."])
  end
end
