require "rails_helper"

RSpec.describe "Catalyst::SendEmailJob" do
  let(:email_log) { Catalyst::EmailLog.last }

  before do
    allow(Catalyst.config).to receive(:enable_email_logging).and_return(true)
    allow(Resolv::DNS).to receive(:open).and_return(true)
  end

  def deliver(job_class = Catalyst::SendEmailJob)
    job_class.perform_now(to: "someone@example.com", subject: "Hi", body: "Hello", from: "admin@example.com", notify_on_failure: false)
  end

  def fail_delivery_with(error)
    allow(Catalyst::Mailer).to receive(:catalyst_email).and_raise(error)
  end

  {
    Postmark::InactiveRecipientError.new(406, "", {}) => "Recipient email address is inactive or has bounced.",
    Postmark::InvalidEmailRequestError.new(300, "", {}) => "Invalid email message.",
    Postmark::TimeoutError.new("timed out") => "Postmark API error: timed out.",
    StandardError.new("smtp down") => "smtp down"
  }.each do |error, message|
    it "logs #{error.class} with a readable reason" do
      fail_delivery_with(error)
      deliver

      expect(email_log).to have_attributes(status: "failed", error_code: error.class.name, failure_reason: a_string_starting_with(message))
    end
  end

  context "in an app without the postmark-rails gem" do
    # Loads the job again so its class body runs without the Postmark constant.
    let(:job_class) do
      hide_const("Postmark")
      hide_const("Catalyst::SendEmailJob")
      load Catalyst::Engine.root.join("app/jobs/catalyst/send_email_job.rb")
      Catalyst::SendEmailJob
    end

    after { Catalyst.send(:remove_const, :SendEmailJob) if Catalyst.const_defined?(:SendEmailJob, false) }

    it "logs a delivered email as sent" do
      mail = instance_double(ActionMailer::MessageDelivery, deliver_now: Object.new)
      allow(Catalyst::Mailer).to receive(:catalyst_email).and_return(mail)
      deliver(job_class)

      expect(email_log).to have_attributes(status: "processing", failure_reason: nil, message_id: nil)
      expect(email_log.sent_at).to be_present
    end

    it "logs a failed delivery with the original error" do
      fail_delivery_with(StandardError.new("smtp down"))
      deliver(job_class)

      expect(email_log).to have_attributes(status: "failed", error_code: "StandardError", failure_reason: "smtp down")
    end
  end
end
