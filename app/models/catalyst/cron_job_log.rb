# frozen_string_literal: true

class Catalyst::CronJobLog < ApplicationRecord
  self.table_name = "ct_cron_job_logs"

  include Catalyst::Admin::CronJobLog

  belongs_to :cron_job, class_name: "Catalyst::CronJob", foreign_key: :cron_job_id, touch: :last_run_at

  after_save_commit :keep_last_10_records

  delegate :name, to: :cron_job, prefix: true, allow_nil: true

  enum :status, %i[scheduled processing success failed]
  enum :trigger, {schedule: "schedule", manual: "manual"}, prefix: true

  # Atomic, so a run delivered to two workers still runs its command once.
  def claim!
    claimed = self.class.where(id:, status: :scheduled)
      .update_all(status: self.class.statuses[:processing], started_at: Time.current, updated_at: Time.current)
    reload if claimed == 1
    claimed == 1
  end

  def cron_job_link
    "#{Catalyst::Engine.mount_path}/ct_cron_job_logs/#{id}"
  end

  def duration
    return unless started_at

    end_time = completed_at || (Time.current if processing?)
    return unless end_time

    elapsed_seconds = [(end_time - started_at).to_i, 0].max
    minutes, seconds = elapsed_seconds.divmod(60)
    hours, minutes = minutes.divmod(60)

    format("%02d:%02d:%02d", hours, minutes, seconds)
  end

  def format_log_output
    return unless execution_log

    execution_log.split("\n").map { |line| "<p>#{line}</p>" }.join
  end

  private

  def keep_last_10_records
    logs_to_delete = cron_job.cron_job_logs.order(created_at: :desc).offset(10)

    logs_to_delete.destroy_all if logs_to_delete.any?
  end
end
