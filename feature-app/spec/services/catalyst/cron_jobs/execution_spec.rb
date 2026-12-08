require "rails_helper"

RSpec.describe Catalyst::CronJobs::Execution do
  let(:command) { "echo hello" }
  let(:job) { Catalyst::CronJob.create!(name: "Echo #{SecureRandom.hex(3)}", cron_string: "@daily", command:, status: :active) }
  let(:log) { job.cron_job_logs.create!(status: :scheduled, scheduled_for: Time.current) }

  before { allow(described_class).to receive(:notify_failure) }

  it "runs the command and stores its output" do
    described_class.perform(log.id)

    expect(log.reload).to have_attributes(status: "success", completed_at: be_present)
    expect(log.execution_log).to include("hello")
  end

  context "when the command fails" do
    let(:command) { "exit 3" }

    it "marks the run failed and notifies" do
      described_class.perform(log.id)

      expect(log.reload).to be_failed
      expect(log.execution_log).to include("Command failed with exit status 3")
      expect(described_class).to have_received(:notify_failure).with(log, "Command failed with exit status 3")
    end
  end

  it "runs a log only once when its job is delivered twice" do
    described_class.perform(log.id)
    allow(Open3).to receive(:popen3)

    described_class.perform(log.id)

    expect(Open3).not_to have_received(:popen3)
  end

  it "does nothing for a log that no longer exists" do
    expect { described_class.perform(0) }.not_to raise_error
  end
end
