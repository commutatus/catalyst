# frozen_string_literal: true

# Deprecated: cron jobs are now booked by Catalyst::Scheduling::Dispatcher and run by Catalyst::CronJobRunWorker.
# Kept so jobs queued under this class during an upgrade, or enqueued by host apps, still run once. Remove in the next
# major version.
class CronJobWorker
  include Sidekiq::Worker

  sidekiq_options queue: :ct_cron, retry: false

  def perform(cron_job_id)
    cron_job = Catalyst::CronJob.find_by(id: cron_job_id)
    return if cron_job.nil?

    log = cron_job.cron_job_logs.create!(status: :scheduled, scheduled_for: Time.current, trigger: :manual)
    Catalyst::CronJobs::Execution.perform(log.id)
  end
end
