# frozen_string_literal: true

class Catalyst::CronJob < ApplicationRecord
  self.table_name = "ct_cron_jobs"

  has_paper_trail
  include Catalyst::Admin::CronJob

  enum :status, %i[disabled active]

  has_many :cron_job_logs, class_name: "Catalyst::CronJobLog", foreign_key: :cron_job_id, dependent: :destroy
  has_many :notifiables, as: :notifiable, dependent: :destroy, class_name: "Catalyst::Notifiable"

  PREDEFINED_CRON_STRING = {
    "@hourly" => "0 * * * *",
    "@daily" => "0 0 * * *",
    "@weekly" => "0 0 * * 0",
    "@monthly" => "0 0 1 * *",
    "@yearly" => "0 0 1 1 *"
  }.freeze

  has_one :last_run_log, -> { order(completed_at: :desc) }, class_name: "Catalyst::CronJobLog", foreign_key: :cron_job_id

  validates :cron_string, :command, presence: true
  validates :name, presence: true, uniqueness: true
  validate :command_is_registered, if: -> { command.present? && command_changed? }

  accepts_nested_attributes_for :cron_job_logs, allow_destroy: true
  accepts_nested_attributes_for :notifiables, allow_destroy: true

  after_save_commit :schedule_job

  after_destroy :remove_job

  scope :active, -> { where(status: :active) }

  scope :filter_last_run_status, lambda { |status, _condition = nil|
    if status == "scheduled"
      left_joins(:cron_job_logs).where(ct_cron_job_logs: {id: nil}).distinct
    else
      left_joins(:cron_job_logs).where(ct_cron_job_logs: {status: status}).distinct
    end
  }

  def formatted_cron_string
    PREDEFINED_CRON_STRING[cron_string].presence || cron_string
  end

  def schedule_job
    remove_job
    create_job
    disable_job if status == "disabled"
  end

  def disable_job
    Sidekiq::Cron::Job.find(name, Catalyst::CronNamespace::NAME)&.disable!
  end

  def execute_job
    return unless status == "active"

    Sidekiq::Cron::Job.find(name, Catalyst::CronNamespace::NAME)&.enqueue!
  end

  def create_job
    Sidekiq::Cron::Job.create(
      name: name,
      cron: formatted_cron_string,
      class: "CronJobWorker",
      args: [id],
      queue: "ct_cron",
      namespace: Catalyst::CronNamespace::NAME
    )
  end

  def remove_job
    job = Sidekiq::Cron::Job.find(name, Catalyst::CronNamespace::NAME)
    job&.destroy
  end

  def registered_job
    Catalyst.config.cron_jobs.find(command)
  end

  def last_run_status
    last_run_log&.status || "scheduled"
  end

  def last_run_output
    last_run_log&.execution_log&.truncate(1000)
  end

  private

  def command_is_registered
    errors.add(:command, "is not a registered cron job") unless registered_job
  end
end
