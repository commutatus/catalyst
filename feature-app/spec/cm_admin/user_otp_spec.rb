require "rails_helper"

RSpec.describe User, type: :model do
  let(:user) { FactoryBot.create(:user) }

  before do
    allow(Catalyst).to receive(:send_email)
  end

  describe "#create_otp_request" do
    it "creates a six-digit active request" do
      request = user.create_otp_request

      expect(request).to be_persisted
      expect(request).to be_created
      expect(request.otp).to match(/\A\d{6}\z/)
    end

    it "times out old requests and cancels a previous active request" do
      timed_out_request = user.otp_requests.create!(otp: "111111", status: :created)
      timed_out_request.update_column(:created_at, 16.minutes.ago)
      active_request = user.otp_requests.create!(otp: "222222", status: :created)

      user.create_otp_request

      expect(timed_out_request.reload).to be_time_out
      expect(timed_out_request.expired_at).to be_present
      expect(active_request.reload).to be_cancelled
      expect(active_request.expired_at).to be_present
    end

    it "returns an invalid request when the resend limit has been reached" do
      5.times { |index| user.otp_requests.create!(otp: "12345#{index}", status: :created) }

      request = user.create_otp_request

      expect(request).not_to be_persisted
      expect(request.errors.full_messages).to include(
        "You’ve reached the resend limit. Please wait 30 seconds before trying again."
      )
    end
  end

  describe "#verify_otp?" do
    it "verifies the matching active OTP" do
      request = user.otp_requests.create!(otp: "123456", status: :created)

      expect(user.verify_otp?("123456")).to be true
      expect(request.reload).to be_verified
      expect(request.verified_at).to be_present
    end

    it "does not verify an incorrect OTP" do
      request = user.otp_requests.create!(otp: "123456", status: :created)

      expect(user.verify_otp?("654321")).to be false
      expect(request.reload).to be_created
    end

    it "times out an expired OTP and rejects it" do
      request = user.otp_requests.create!(otp: "123456", status: :created)
      request.update_column(:created_at, 16.minutes.ago)

      expect(user.verify_otp?("123456")).to be false
      expect(request.reload).to be_time_out
      expect(request.expired_at).to be_present
    end

    it "rejects verification when there is no active OTP" do
      expect(user.verify_otp?("123456")).to be false
    end
  end
end
