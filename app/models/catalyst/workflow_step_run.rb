class Catalyst::WorkflowStepRun < ApplicationRecord
  self.table_name = "ct_workflow_step_runs"

  enum :state, {pending: 0, running: 1, succeeded: 2, skipped: 3, failed: 4}

  belongs_to :workflow_run, class_name: "Catalyst::WorkflowRun", inverse_of: :step_runs

  def output_summary = output.map { |key, value| "#{key.humanize}: #{value}" }.join(", ")
end
