# frozen_string_literal: true

# Runs a shell command as the server, with full access, so unlike Catalyst::Workflow it is managed only by developers
# and admins and never exposed to Catalyst AI.
class Catalyst::CronJob < ApplicationRecord
  self.table_name = "ct_cron_jobs"

  # Shell commands can run for a long time; a run still processing after this is treated as killed.
  STUCK_RUN_AFTER = 6.hours
  LOST_ENQUEUE_AFTER = 10.minutes
  RECOVERY_BATCH_SIZE = 100

  has_paper_trail
  include Catalyst::Admin::CronJob
  include Catalyst::Schedulable

  enum :status, %i[disabled active]

  has_many :cron_job_logs, class_name: "Catalyst::CronJobLog", foreign_key: :cron_job_id, dependent: :destroy
  has_many :notifiables, as: :notifiable, dependent: :destroy, class_name: "Catalyst::Notifiable"

  PREDEFINED_CRON_STRING = Catalyst::Scheduling::Schedule::PRESETS

  has_one :last_run_log, -> { order(completed_at: :desc) }, class_name: "Catalyst::CronJobLog", foreign_key: :cron_job_id

  validates :command, presence: true
  validates :name, presence: true, uniqueness: true

  accepts_nested_attributes_for :cron_job_logs, allow_destroy: true
  accepts_nested_attributes_for :notifiables, allow_destroy: true

  scope :active, -> { where(status: :active) }

  scope :filter_last_run_status, lambda { |status, _condition = nil|
    if status == "scheduled"
      left_joins(:cron_job_logs).where(ct_cron_job_logs: {id: nil}).distinct
    else
      left_joins(:cron_job_logs).where(ct_cron_job_logs: {status: status}).distinct
    end
  }

  def self.enqueue_run(log_id) = Catalyst::CronJobRunWorker.perform_async(log_id)

  def self.recover_stuck_runs(now)
    # A crash between booking a run and pushing it to Sidekiq leaves it scheduled forever; claim! makes a re-push safe.
    Catalyst::CronJobLog.scheduled.where.not(scheduled_for: nil).where(created_at: ..(now - LOST_ENQUEUE_AFTER))
      .limit(RECOVERY_BATCH_SIZE).pluck(:id).each { |log_id| enqueue_run(log_id) }

    # A worker stopped mid-command (deploy, OOM) leaves its log processing forever. It is failed, not re-run, because
    # repeating a half-finished shell command could do its work twice.
    Catalyst::CronJobLog.processing.where(started_at: ..(now - STUCK_RUN_AFTER)).limit(RECOVERY_BATCH_SIZE).each do |log|
      message = "the run did not finish within #{STUCK_RUN_AFTER.inspect}; its worker was probably stopped"
      log.update!(status: :failed, execution_log: [log.execution_log, message].compact_blank.join("\n\n"), completed_at: now)
      Catalyst::CronJobs::Execution.notify_failure(log, message)
    end
  end

  def formatted_cron_string
    PREDEFINED_CRON_STRING[cron_string].presence || cron_string
  end

  def book_run(scheduled_for, now)
    result = Catalyst::CronJobLog.insert_all(
      [{cron_job_id: id, scheduled_for:, trigger: "schedule", status: Catalyst::CronJobLog.statuses[:scheduled],
        created_at: now, updated_at: now}],
      unique_by: %i[cron_job_id scheduled_for], returning: %w[id]
    )
    result.rows.first&.first
  end

  def run_now!
    log = cron_job_logs.create!(status: :scheduled, scheduled_for: Time.current, trigger: :manual)
    self.class.enqueue_run(log.id)
    log
  end

  # Kept for host apps that call it; the admin "Execute Job" action uses it too.
  def execute_job
    run_now! if active?
  end

  # Kept for host apps that call it. Schedules now live in next_run_at, which saving already keeps up to date.
  def schedule_job
    update_columns(next_run_at: active? ? schedule.next_time : nil)
  end

  def last_run_status
    last_run_log&.status || "scheduled"
  end

  def last_run_output
    last_run_log&.execution_log&.truncate(1000)
  end
end
