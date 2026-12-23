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

  it "explains Postmark errors, using the parent's message for error classes without their own" do
    fail_delivery_with(Postmark::InvalidEmailRequestError.new(300, "", {}))
    deliver

    expect(email_log).to have_attributes(status: "failed", error_code: "Postmark::InvalidEmailRequestError",
      failure_reason: a_string_starting_with("Invalid email message."))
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
