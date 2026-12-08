# frozen_string_literal: true

# Retries are off: a retried shell command could run twice; recover_stuck_runs covers stopped workers.
class Catalyst::CronJobRunWorker
  include Sidekiq::Worker

  sidekiq_options queue: :ct_cron, retry: false

  def perform(log_id)
    Catalyst::CronJobs::Execution.perform(log_id)
  end
end
