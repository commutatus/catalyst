require "rails_helper"

RSpec.describe Catalyst::DeliveryProviders::Email do
  let(:project_name) { Rails.configuration.x.project_settings.name }

  before { allow(Catalyst).to receive(:send_email) }

  it "sends the OTP email" do
    described_class.new.deliver(email: "user@example.com", otp: "123456")

    expect(Catalyst).to have_received(:send_email).with(
      to: "user@example.com",
      subject: "123456 is your OTP for #{project_name}",
      partial_file_path: "catalyst/mailers/otp/otp_email",
      partial_locals: {otp: "123456", project_name:},
      record: nil
    )
  end

  it "passes the record on so the email log links to it" do
    user = FactoryBot.create(:user)

    described_class.new.deliver(email: user.email, otp: "123456", record: user)

    expect(Catalyst).to have_received(:send_email).with(hash_including(record: user))
  end

  context "when the email is sent" do
    include ActiveJob::TestHelper

    before { allow(Catalyst).to receive(:send_email).and_call_original }

    it "enqueues the email with the record for the email log" do
      user = FactoryBot.create(:user)

      expect { described_class.new.deliver(email: user.email, otp: "123456", record: user) }
        .to have_enqueued_job(Catalyst::SendEmailJob).with(hash_including(record_type: "User", record_id: user.id))
    end
  end
end
