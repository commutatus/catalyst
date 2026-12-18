require "rails_helper"

RSpec.describe Catalyst::Auth::AuthenticateOtp do
  let(:user) { FactoryBot.create(:user) }

  before do
    allow(Catalyst.config).to receive(:user_lookup).and_return(->(identifier) { User.find_by(email: identifier) })
    allow(Catalyst).to receive(:send_email)
  end

  it "authenticates with a valid active OTP" do
    otp_request = Catalyst::OtpRequest.generate!(user:, delivery_channel: :email)

    result = described_class.call(identifier: user.email, otp: otp_request.otp.to_s)

    expect(result[:success]).to be true
    expect(result[:user]).to eq(user)
    expect(user.otp_requests.last).to be_verified
  end

  it "rejects an invalid OTP" do
    Catalyst::OtpRequest.generate!(user:, delivery_channel: :email)

    result = described_class.call(identifier: user.email, otp: "000000")

    expect(result[:success]).to be false
    expect(result[:errors]).to eq(["Invalid OTP"])
  end

  it "rejects an unknown identifier" do
    result = described_class.call(identifier: "missing@example.com", otp: "123456")

    expect(result[:success]).to be false
    expect(result[:errors]).to eq(["Invalid OTP"])
  end

  it "rejects a user without admin access and leaves the OTP unused" do
    otp_request = Catalyst::OtpRequest.generate!(user:, delivery_channel: :email)
    allow_any_instance_of(User).to receive(:can_access_admin_panel?).and_return(false)

    result = described_class.call(identifier: user.email, otp: otp_request.otp.to_s)

    expect(result).to eq(success: false, user: nil, errors: ["Invalid OTP"])
    expect(otp_request.reload).to be_created
  end
end
