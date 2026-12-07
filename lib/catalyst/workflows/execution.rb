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
        Rails.error.report(e, handled: true, context: {workflow_id: @workflow.id, workflow_run_id: @run.id}) unless Workflows.expected_failure?(e)
        @run.update!(state: :failed, error_message: Workflows.failure_message(e), completed_at: Time.current)
        paused = @workflow.record_failure!
        notify_owner(paused:) if paused || @workflow.failure_streak == 1
      end

      private

      def notify_owner(paused:)
        email = @workflow.owner.try(:email)
        return if email.blank?

        Catalyst.send_email(
          to: email,
          subject: paused ? "Workflow paused: #{@workflow.name}" : "Workflow failed: #{@workflow.name}",
          body: failure_body(paused),
          button_text: ("View run" if run_url),
          button_link: run_url
        )
      rescue => e
        Rails.error.report(e, handled: true, context: {workflow_id: @workflow.id})
      end

      def failure_body(paused)
        message = "\"#{@workflow.name}\" failed: #{@run.error_message}."
        return "#{message} It has failed #{@workflow.failure_streak} times in a row and has been paused; resume it once the problem is fixed." if paused

        "#{message} It will try again at its next scheduled time."
      end

      def run_url = Catalyst.record_url_for(@run)
    end
  end
end
