# frozen_string_literal: true

class CronJobSchedulerJob < ActiveJob::Base
  queue_as :cm_cron_scheduler

  def perform
    due_jobs = CmCronJob.active.where('next_run_at <= ?', Time.current)

    due_jobs.find_each do |cron_job|
      cron_job.update_next_run_at!
      CronJobExecutionJob.perform_later(cron_job.id)
    rescue StandardError => e
      Rails.logger.error "Failed to dispatch cron job #{cron_job.name}: #{e.message}"
    end
  end
end
