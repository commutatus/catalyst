# frozen_string_literal: true

# Retries are off on purpose: a retried shell command could run twice. Catalyst::CronJob.recover_stuck_runs handles
# workers that are stopped mid-run.
class Catalyst::CronJobRunWorker
  include Sidekiq::Worker

  sidekiq_options queue: :ct_cron, retry: false

  def perform(log_id)
    Catalyst::CronJobs::Execution.perform(log_id)
  end
end
