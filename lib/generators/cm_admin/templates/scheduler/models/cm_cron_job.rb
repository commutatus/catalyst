# frozen_string_literal: true

class CmCronJob < ApplicationRecord
  include CmAdmin::CmCronJob
  enum :status, %i[disabled active]

  store_accessor :status_change_log

  has_many :cron_job_logs, lambda {
    order('completed_at DESC')
  }, class_name: 'CmCronJobLog', foreign_key: :cron_job_id, dependent: :destroy

  has_one :last_run_log, -> { order('completed_at DESC') }, class_name: 'CmCronJobLog', foreign_key: :cron_job_id

  validates :name, :command, presence: true
  validates :cron_string, presence: true

  accepts_nested_attributes_for :cron_job_logs, allow_destroy: true

  after_save_commit :schedule_job

  after_destroy :remove_job

  scope :active, -> { where(status: :active) }

  scope :with_last_run_status, lambda { |status|
    left_joins(:last_run_log).where("cm_cron_job_logs.status_change_log->>'status' = ?", status.to_s).distinct
  }

  def formatted_cron_string
    predefined_cron_strings = {
      '@hourly' => '0 * * * *',
      '@daily' => '0 0 * * *',
      '@weekly' => '0 0 * * 0',
      '@monthly' => '0 0 1 * *',
      '@yearly' => '0 0 1 1 *'
    }

    predefined_cron_strings[cron_string] || cron_string
  end

  def schedule_job
    remove_job
    create_job
    disable_job if status == 'disabled'
  end

  def disable_job
    Sidekiq::Cron::Job.find(name)&.disable!
  end

  def execute_job
    return unless status == 'active'

    Sidekiq::Cron::Job.find(name)&.enqueue!
  end

  def create_job
    Sidekiq::Cron::Job.create(
      name: name,
      cron: formatted_cron_string,
      class: 'CronJobWorker',
      args: [id],
      queue: 'cm_cron',
      namespace: 'cm_cron'
    )
  end

  def remove_job
    job = Sidekiq::Cron::Job.find(name)
    job&.destroy
  end

  def last_run_status
    last_run_log&.change_log_status || 'scheduled'
  end

  def last_run_output
    last_run_log&.change_log_output&.truncate(1000)
  end
end
