require "rails_helper"

RSpec.describe Catalyst::OtpRequest, type: :model do
  let(:user) { FactoryBot.create(:user) }

  before do
    allow(Catalyst).to receive(:send_email)
  end

  describe "scopes" do
    let!(:active_request) { user.otp_requests.create!(otp: "123456", status: :created) }
    let!(:verified_request) { user.otp_requests.create!(otp: "234567", status: :verified) }
    let!(:resent_request) { user.otp_requests.create!(otp: "345678", status: :resent) }
    let!(:timed_out_request) { user.otp_requests.create!(otp: "456789", status: :time_out) }
    let!(:cancelled_request) { user.otp_requests.create!(otp: "567890", status: :cancelled) }
    let!(:old_request) do
      request = user.otp_requests.build(otp: "678901", status: :created)
      request.save!(validate: false)
      request.update_column(:created_at, 16.minutes.ago)
      request
    end

    it "returns only recent created requests from active" do
      expect(described_class.active).to include(active_request)
      expect(described_class.active).not_to include(old_request, verified_request)
    end

    it "returns created requests older than fifteen minutes from timed_out" do
      expect(described_class.timed_out).to include(old_request)
      expect(described_class.timed_out).not_to include(active_request)
    end

    it "returns terminal and old created requests from expired" do
      expect(described_class.expired).to include(resent_request, timed_out_request, cancelled_request, old_request)
      expect(described_class.expired).not_to include(active_request, verified_request)
    end

    it "returns unverified requests" do
      expect(described_class.unverified).to include(active_request, resent_request, timed_out_request, cancelled_request)
      expect(described_class.unverified).not_to include(verified_request)
    end

    it "filters by status and returns all requests when no status is supplied" do
      expect(described_class.status_filter(:verified)).to contain_exactly(verified_request)
      expect(described_class.status_filter(nil)).to include(
        active_request, verified_request, resent_request, timed_out_request, cancelled_request, old_request
      )
    end
  end

  describe "email delivery" do
    it "sends the generated OTP to the associated user after creation" do
      request = user.otp_requests.create!(otp: "123456", status: :created)

      expect(Catalyst).to have_received(:send_email).with(
        to: user.email,
        subject: "Your #{Rails.configuration.x.project_settings.name} OTP is 123456",
        partial_file_path: "catalyst/mailers/otp/otp_email",
        partial_locals: {otp: "123456", project_name: Rails.configuration.x.project_settings.name}
      )
      expect(request).to be_persisted
    end

    it "uses email as the only delivery channel" do
      expect(described_class.delivery_channel_for(user.email)).to eq(:email)
      expect(described_class.delivery_channel_for("+1 555 0100")).to eq(:email)
    end
  end

  describe "resend limit" do
    it "rejects a sixth OTP request within thirty seconds" do
      5.times do |index|
        user.otp_requests.create!(otp: "12345#{index}", status: :created)
      end

      request = user.otp_requests.build(otp: "999999", status: :created)

      expect(request).not_to be_valid
      expect(request.errors.full_messages).to include(
        "You’ve reached the resend limit. Please wait 30 seconds before trying again."
      )
    end
  end
end
