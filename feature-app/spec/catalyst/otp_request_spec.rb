require "rails_helper"

RSpec.describe Catalyst::OtpRequest, type: :model do
  let(:user) { FactoryBot.create(:user) }

  before do
    allow(Catalyst).to receive(:send_email)
  end

  describe "scopes" do
    let!(:active_request) { user.otp_requests.create!(otp: "123456", status: :created) }
    let!(:old_request) do
      request = user.otp_requests.build(otp: "678901", status: :created)
      request.save!(validate: false)
      request.update_column(:created_at, 16.minutes.ago)
      request
    end

    it "returns only recent created requests from active" do
      expect(described_class.active).to include(active_request)
      expect(described_class.active).not_to include(old_request)
    end

    it "returns created requests older than fifteen minutes from timed_out" do
      expect(described_class.timed_out).to include(old_request)
      expect(described_class.timed_out).not_to include(active_request)
    end
  end

  describe ".generate!" do
    it "creates a six-digit active request for the user" do
      request = described_class.generate!(user:)

      expect(request).to be_persisted
      expect(request).to be_created
      expect(request.user).to eq(user)
      expect(request.otp).to match(/\A\d{6}\z/)
    end

    it "times out old requests and cancels a previous active request" do
      timed_out_request = user.otp_requests.create!(otp: "111111", status: :created)
      timed_out_request.update_column(:created_at, 16.minutes.ago)
      active_request = user.otp_requests.create!(otp: "222222", status: :created)

      described_class.generate!(user:)

      expect(timed_out_request.reload).to be_time_out
      expect(timed_out_request.expired_at).to be_present
      expect(active_request.reload).to be_cancelled
      expect(active_request.expired_at).to be_present
    end

    it "resolves the user from the email when one exists" do
      request = described_class.generate!(email: user.email)

      expect(request.user_id).to eq(user.id)
    end

    it "keys the request by email when no user exists for it" do
      request = described_class.generate!(email: "new@example.com")

      expect(request.user).to be_nil
      expect(request.email).to eq("new@example.com")
    end

    it "raises when the resend limit is reached" do
      5.times { |index| user.otp_requests.create!(otp: "12345#{index}", status: :created) }

      expect { described_class.generate!(user:) }.to raise_error(ActiveRecord::RecordInvalid)
    end
  end

  describe ".verify?" do
    it "verifies the matching active OTP" do
      request = user.otp_requests.create!(otp: "123456", status: :created)

      expect(described_class.verify?(user:, otp: "123456")).to be true
      expect(request.reload).to be_verified
      expect(request.verified_at).to be_present
    end

    it "rejects an incorrect OTP" do
      request = user.otp_requests.create!(otp: "123456", status: :created)

      expect(described_class.verify?(user:, otp: "654321")).to be false
      expect(request.reload).to be_created
    end

    it "times out an expired OTP and rejects it" do
      request = user.otp_requests.create!(otp: "123456", status: :created)
      request.update_column(:created_at, 16.minutes.ago)

      expect(described_class.verify?(user:, otp: "123456")).to be false
      expect(request.reload).to be_time_out
      expect(request.expired_at).to be_present
    end

    it "uses the configured expiry" do
      allow(Catalyst.config).to receive(:otp_expiry).and_return(5.minutes)
      request = user.otp_requests.create!(otp: "123456", status: :created)
      request.update_column(:created_at, 6.minutes.ago)

      expect(described_class.verify?(user:, otp: "123456")).to be false
      expect(request.reload).to be_time_out
    end

    it "cancels other active requests once one is verified" do
      older = user.otp_requests.create!(otp: "123456", status: :created)
      newest = user.otp_requests.create!(otp: "222222", status: :created)

      expect(described_class.verify?(user:, otp: "222222")).to be true
      expect(newest.reload).to be_verified
      expect(older.reload).to be_cancelled
    end

    it "verifies an email-keyed request without a user" do
      request = described_class.generate!(email: "new@example.com")

      expect(described_class.verify?(email: "new@example.com", otp: request.otp)).to be true
      expect(request.reload).to be_verified
    end

    context "with a cache store" do
      before { allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new) }

      it "accepts the code on the last allowed attempt" do
        user.otp_requests.create!(otp: "123456", status: :created)
        (Catalyst.config.otp_max_attempts - 1).times { described_class.verify?(user:, otp: "654321") }

        expect(described_class.verify?(user:, otp: "123456")).to be true
      end

      it "rejects the code once the attempts are used up" do
        user.otp_requests.create!(otp: "123456", status: :created)
        Catalyst.config.otp_max_attempts.times { described_class.verify?(user:, otp: "654321") }

        expect(described_class.verify?(user:, otp: "123456")).to be false
      end

      it "uses the configured number of attempts" do
        allow(Catalyst.config).to receive(:otp_max_attempts).and_return(1)
        user.otp_requests.create!(otp: "123456", status: :created)
        described_class.verify?(user:, otp: "654321")

        expect(described_class.verify?(user:, otp: "123456")).to be false
      end

      it "allows new attempts on a new code" do
        user.otp_requests.create!(otp: "123456", status: :created)
        Catalyst.config.otp_max_attempts.times { described_class.verify?(user:, otp: "654321") }
        request = described_class.generate!(user:)

        expect(described_class.verify?(user:, otp: request.otp)).to be true
      end
    end

    it "returns false when neither user nor email is given" do
      expect(described_class.verify?(otp: "123456")).to be false
    end

    it "returns false for a blank OTP" do
      expect(described_class.verify?(user:, otp: "")).to be false
    end
  end

  describe "configuration" do
    let(:config) { Catalyst::Configuration.new }

    it "allows five attempts in fifteen minutes by default" do
      expect(config).to have_attributes(otp_max_attempts: 5, otp_expiry: 15.minutes)
    end

    it "rejects values that would disable sign-in or the limit" do
      [nil, 0, "5"].each { |value| expect { config.otp_max_attempts = value }.to raise_error(ArgumentError) }
      [nil, 0.minutes, 15].each { |value| expect { config.otp_expiry = value }.to raise_error(ArgumentError) }
    end
  end

  describe "customisation" do
    around do |example|
      Catalyst::Customisation::OtpRequest.class_eval do
        def after_verified
          update_column(:otp, "hooked-#{id}")
        end
      end
      example.run
    ensure
      Catalyst::Customisation::OtpRequest.class_eval do
        remove_method :after_verified
        def after_verified
        end
      end
    end

    it "runs the overridden hook on the verified request" do
      request = user.otp_requests.create!(otp: "123456", status: :created)

      expect(described_class.verify?(user:, otp: "123456")).to be true
      expect(request.reload.otp).to eq("hooked-#{request.id}")
    end

    it "runs the overridden hook for email-keyed verification" do
      request = described_class.generate!(email: "new@example.com")

      expect(described_class.verify?(email: "new@example.com", otp: request.otp)).to be true
      expect(request.reload.otp).to eq("hooked-#{request.id}")
    end

    it "does not run the overridden hook when verification fails" do
      request = user.otp_requests.create!(otp: "123456", status: :created)

      expect(described_class.verify?(user:, otp: "654321")).to be false
      expect(request.reload.otp).to eq("123456")
    end
  end

  describe "email delivery" do
    it "sends the generated OTP to the associated user after creation" do
      request = user.otp_requests.create!(otp: "123456", status: :created)

      expect(Catalyst).to have_received(:send_email).with(
        to: user.email,
        subject: "123456 is your OTP for #{Rails.configuration.x.project_settings.name}",
        partial_file_path: "catalyst/mailers/otp/otp_email",
        partial_locals: {otp: "123456", project_name: Rails.configuration.x.project_settings.name},
        record: request
      )
      expect(request).to be_persisted
    end

    it "shows the configured expiry in the email" do
      allow(Catalyst.config).to receive(:otp_expiry).and_return(10.minutes)

      body = ApplicationController.render(partial: "catalyst/mailers/otp/otp_email", locals: {otp: "123456", project_name: "Demo"})

      expect(body).to include("valid for 10 minutes")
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
        "You've reached the resend limit. Please wait 30 seconds before trying again."
      )
    end
  end
end
