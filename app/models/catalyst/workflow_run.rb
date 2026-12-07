class Catalyst::WorkflowRun < ApplicationRecord
  self.table_name = "ct_workflow_runs"

  STATE_BADGE_CLASS = {queued: "ct-badge-gray", running: "ct-badge-orange", succeeded: "ct-badge-green",
                       skipped: "ct-badge-yellow", failed: "ct-badge-red", never_run: "ct-badge-gray"}.freeze

  include Catalyst::Admin::WorkflowRun

  enum :state, {queued: 0, running: 1, succeeded: 2, skipped: 3, failed: 4}
  enum :trigger, {schedule: "schedule", manual: "manual"}, prefix: true

  belongs_to :workflow, class_name: "Catalyst::Workflow", inverse_of: :runs
  belongs_to :workflow_version, class_name: "Catalyst::WorkflowVersion", inverse_of: :runs
  has_many :step_runs, -> { order(:position) }, class_name: "Catalyst::WorkflowStepRun", foreign_key: :workflow_run_id,
    inverse_of: :workflow_run, dependent: :destroy

  scope :only_owned, -> { joins(:workflow).where(ct_workflows: {owner_id: ::Current.user&.id}) }

  delegate :name, to: :workflow, prefix: true

  def version_number = workflow_version&.number

  def duration
    return unless started_at && completed_at

    "#{(completed_at - started_at).round(1)}s"
  end

  # Claims a queued run for one worker, so a job delivered twice still executes it once.
  def claim!
    claimed = self.class.where(id:, state: :queued).update_all(state: self.class.states[:running], started_at: Time.current,
      updated_at: Time.current)
    reload if claimed == 1
    claimed == 1
  end

  def enqueue_after_commit
    run_id = id
    ActiveRecord.after_all_transactions_commit { Catalyst::WorkflowRunWorker.perform_async(run_id) }
  end
end
