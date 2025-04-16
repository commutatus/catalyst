# frozen_string_literal: true

class CmCronJobLog < ApplicationRecord
  include CmAdmin::CmCronJobLog
  belongs_to :cron_job, class_name: 'CmCronJob', foreign_key: :cron_job_id, touch: :last_run_at

  validates :status_change_log, :completed_at, presence: true

  store_accessor :status_change_log, :status, :output

  after_save_commit :keep_last_10_records

  delegate :name, to: :cron_job, prefix: true, allow_nil: true

  scope :status,  lambda { |status|
    where("status_change_log ->> 'status' = ?", status.to_s)
  }

  def change_log_status
    status_change_log['status'] = status_change_log['status'].to_s
  end

  def change_log_output
    status_change_log['output'] = status_change_log['output'].to_s
  end

  def cron_job_link
    "/cm_admin/cm_cron_job_logs/#{id}"
  end

  def format_log_output
    change_log_output.split("\n").map { |line| "<p>#{line}</p>" }.join
  end

  private

  def keep_last_10_records
    logs_to_delete = cron_job.cron_job_logs.order(created_at: :desc).offset(10)

    logs_to_delete.destroy_all if logs_to_delete.any?
  end
end
