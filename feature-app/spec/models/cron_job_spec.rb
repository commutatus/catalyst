require "rails_helper"

RSpec.describe Catalyst::CronJob do
  include ActiveSupport::Testing::TimeHelpers

  before { allow(Catalyst::CronJobRunWorker).to receive(:perform_async) }

  def build_job(**attributes)
    described_class.new(name: "Nightly #{SecureRandom.hex(3)}", cron_string: "0 2 * * *", command: "echo hi", **attributes)
  end

  describe "scheduling" do
    it "schedules the next run when an active job is saved" do
      travel_to(Time.utc(2026, 12, 8, 1, 0)) do
        job = build_job(status: :active).tap(&:save!)

        expect(job.next_run_at).to eq(Time.utc(2026, 12, 8, 2, 0))
      end
    end

    it "counts the next run in the job's time zone" do
      travel_to(Time.utc(2026, 12, 8, 0, 0)) do
        job = build_job(status: :active, time_zone: "Asia/Kolkata").tap(&:save!)

        expect(job.next_run_at).to eq(Time.utc(2026, 12, 8, 20, 30))
      end
    end

    it "has no next run while disabled" do
      expect(build_job(status: :disabled).tap(&:save!).next_run_at).to be_nil
    end

    it "schedules a job when it is enabled" do
      job = build_job(status: :disabled).tap(&:save!)

      job.active!

      expect(job.next_run_at).to be > Time.current
    end

    it "rejects invalid cron strings and time zones" do
      expect(build_job(cron_string: "every night")).not_to be_valid
      expect(build_job(time_zone: "Mars/Olympus")).not_to be_valid
    end

    it "allows schedules that run every minute" do
      expect(build_job(cron_string: "* * * * *")).to be_valid
    end
  end

  describe "#run_now!" do
    it "records a manual run and enqueues it" do
      job = build_job(status: :active).tap(&:save!)

      log = job.run_now!

      expect(log).to have_attributes(status: "scheduled", trigger: "manual")
      expect(Catalyst::CronJobRunWorker).to have_received(:perform_async).with(log.id)
    end
  end

  describe "#book_run" do
    it "books each scheduled time once" do
      job = build_job(status: :active).tap(&:save!)
      at = Time.utc(2026, 12, 9, 2, 0)

      first = job.book_run(at, Time.current)
      second = job.book_run(at, Time.current)

      expect(first).to be_present
      expect(second).to be_nil
      expect(job.cron_job_logs.sole).to have_attributes(scheduled_for: at, status: "scheduled", trigger: "schedule")
    end
  end

  # Cron jobs run shell commands as the server, so their MCP tools hand Catalyst AI shell access; run logs stay hidden.
  describe "Catalyst AI access" do
    before { allow(Catalyst.config).to receive(:mcp_enabled).and_return(true) }

    it "exposes cron jobs for list, read and write but keeps run logs hidden" do
      cron_job = Catalyst::Model.find_by(name: "Catalyst::CronJob")
      cron_log = Catalyst::Model.find_by(name: "Catalyst::CronJobLog")

      expect(Catalyst::Mcp::Registry.mcp_models).to include(cron_job)
      expect(Catalyst::Mcp::Registry.mcp_models).not_to include(cron_log)
      expect(cron_job.available_mcp_actions).to eq(%i[list get aggregate create update])
    end
  end

  describe "CronJobLog#claim!" do
    it "lets only one worker claim a scheduled run" do
      job = build_job(status: :active).tap(&:save!)
      log = job.cron_job_logs.create!(status: :scheduled, scheduled_for: Time.current)

      expect(log.claim!).to be(true)
      expect(Catalyst::CronJobLog.find(log.id).claim!).to be(false)
      expect(log.reload).to have_attributes(status: "processing", started_at: be_present)
    end
  end
end
