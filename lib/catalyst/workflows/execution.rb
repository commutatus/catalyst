module Catalyst
  module Workflows
    # One run's lifecycle: claim it, execute the version it was booked with, record the outcome and tell the owner when
    # it first fails or is paused after repeated failures.
    class Execution
      def self.perform(run_id)
        run = Catalyst::WorkflowRun.find_by(id: run_id)
        new(run).perform if run&.claim!
      end

      def initialize(run)
        @run = run
        @workflow = run.workflow
      end

      def perform
        context = Runner.new(workflow: @workflow, definition: @run.workflow_version.definition, run: @run).call
        @run.update!(state: context.halted? ? :skipped : :succeeded, output_summary: context.summary, completed_at: Time.current)
        @workflow.record_success!
      rescue => e
        Catalyst.report_error(e, workflow_id: @workflow.id, workflow_run_id: @run.id) unless Workflows.expected_failure?(e)
        @run.update!(state: :failed, error_message: Workflows.failure_message(e), completed_at: Time.current)
        @workflow.record_failure!
        Workflows.notify_failure(@workflow, @run)
      end
    end
  end
end
