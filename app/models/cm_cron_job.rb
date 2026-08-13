# frozen_string_literal: true

class CmCronJob < ApplicationRecord
  has_paper_trail
  include CmAdmin::CmCronJob

  enum :status, %i[disabled active]

  has_many :cron_job_logs, class_name: 'CmCronJobLog', foreign_key: :cron_job_id, dependent: :destroy
  has_many :notifiables, as: :notifiable, dependent: :destroy, class_name: 'CmNotifiable'

  has_one :last_run_log, -> { order(completed_at: :desc) }, class_name: 'CmCronJobLog', foreign_key: :cron_job_id

  validates :cron_string, :command, presence: true
  validates :name, presence: true, uniqueness: true
  validate :cron_string_must_be_valid

  accepts_nested_attributes_for :cron_job_logs, allow_destroy: true
  accepts_nested_attributes_for :notifiables, allow_destroy: true

  after_save_commit :schedule_job

  after_destroy :remove_job

  scope :active, -> { where(status: :active) }

  scope :filter_last_run_status, lambda { |status|
    if status == 'scheduled'
      left_joins(:cron_job_logs).where(cm_cron_job_logs: { id: nil }).distinct
    else
      left_joins(:cron_job_logs).where(cm_cron_job_logs: { status: status }).distinct
    end
  }

  def schedule_job
    update_next_run_at!
  end

  def disable_job!
    update!(status: :disabled, next_run_at: nil)
  end

  def execute_job!
    return unless status == 'active'

    CronJobExecutionJob.perform_later(id)
  end

  def remove_job
    update_column(:next_run_at, nil) if persisted?
  end

  def update_next_run_at!
    return update_column(:next_run_at, nil) unless status == 'active'

    next_run = compute_next_run
    return unless next_run

    update_column(:next_run_at, next_run)
  end

  def compute_next_run(from_time = Time.current)
    parsed = Fugit.parse(cron_string)&.next_time(from_time)
    return unless parsed

    Time.zone.at(parsed.seconds, parsed.usec)
  end

  def cron_string_must_be_valid
    return if cron_string.blank?

    unless Fugit.parse(cron_string)
      errors.add(:cron_string, 'is not a valid cron expression (e.g. "0 * * * *" or "@daily")')
    end
  end

  def last_run_status
    last_run_log&.status || 'scheduled'
  end

  def last_run_output
    last_run_log&.execution_log&.truncate(1000)
  end
end
