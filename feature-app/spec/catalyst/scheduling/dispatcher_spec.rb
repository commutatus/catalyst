require "rails_helper"

RSpec.describe Catalyst::Scheduling::Dispatcher do
  include ActiveSupport::Testing::TimeHelpers

  before do
    allow(Catalyst::CronJobRunWorker).to receive(:perform_async)
    allow(Catalyst::CronJobs::Execution).to receive(:notify_failure)
  end

  def create_cron_job(**attributes)
    Catalyst::CronJob.create!(name: "Nightly #{SecureRandom.hex(3)}", cron_string: "0 2 * * *", command: "echo hi",
      status: :active, **attributes)
  end

  it "books one run per due job and moves it to its next time" do
    job = travel_to(Time.utc(2026, 12, 8, 0, 0)) { create_cron_job }
    due_at = job.next_run_at

    travel_to(due_at + 1.minute) do
      expect(described_class.call).to eq(1)
      log = job.cron_job_logs.sole
      expect(log).to have_attributes(scheduled_for: due_at, status: "scheduled", trigger: "schedule")
      expect(job.reload.next_run_at).to eq(due_at + 1.day)
      expect(Catalyst::CronJobRunWorker).to have_received(:perform_async).with(log.id)
    end
  end

  it "skips runs missed during an outage instead of running a backlog" do
    job = travel_to(Time.utc(2026, 12, 8, 0, 0)) { create_cron_job }

    travel_to(job.next_run_at + 3.days) do
      described_class.call

      expect(job.cron_job_logs.count).to eq(1)
      expect(job.reload.next_run_at).to be > Time.current
    end
  end

  it "never books the same scheduled time twice" do
    job = travel_to(Time.utc(2026, 12, 8, 0, 0)) { create_cron_job }
    due_at = job.next_run_at
    job.cron_job_logs.create!(status: :scheduled, scheduled_for: due_at)

    travel_to(due_at + 1.minute) { described_class.call }

    expect(job.cron_job_logs.count).to eq(1)
  end

  it "ignores disabled jobs" do
    job = create_cron_job(status: :disabled)

    travel_to(1.month.from_now) { expect(described_class.call).to eq(0) }
    expect(job.reload.next_run_at).to be_nil
  end

  it "schedules active jobs that have no next run yet, such as rows inserted with SQL" do
    job = create_cron_job
    job.update_columns(next_run_at: nil)

    described_class.call

    expect(job.reload.next_run_at).to be > Time.current
  end

  it "re-enqueues runs whose enqueue was lost" do
    job = create_cron_job
    log = job.cron_job_logs.create!(status: :scheduled, scheduled_for: 20.minutes.ago, created_at: 20.minutes.ago)

    described_class.call

    expect(Catalyst::CronJobRunWorker).to have_received(:perform_async).with(log.id)
  end

  it "fails runs stuck in processing past the timeout and notifies" do
    job = create_cron_job
    log = job.cron_job_logs.create!(status: :processing, started_at: 7.hours.ago)

    described_class.call

    expect(log.reload).to be_failed
    expect(Catalyst::CronJobs::Execution).to have_received(:notify_failure).with(log, /did not finish within 6 hours/)
  end

  it "skips models whose scheduling migration has not run" do
    allow(Catalyst::CronJob).to receive(:column_names).and_return(%w[id cron_string status])

    expect(described_class.call).to eq(0)
  end
end
