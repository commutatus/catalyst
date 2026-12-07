module Catalyst
  module Workflows
    # Executes a definition as the workflow's owner. With a run it records each step as a Catalyst::WorkflowStepRun;
    # in preview it records nothing and delivers nothing, so Catalyst AI can show exactly what a workflow would send.
    class Runner
      def self.preview(workflow) = new(workflow:, definition: workflow.definition, preview: true).call

      def initialize(workflow:, definition:, run: nil, preview: false)
        @workflow = workflow
        @definition = Definition.new(definition)
        @run = run
        @preview = preview
      end

      def call
        raise Error, "the workflow has no owner" if @workflow.owner.nil?

        Workflows.as_user(@workflow.owner) do
          raise Error, "the workflow is no longer valid: #{@definition.errors.to_sentence}" unless @definition.valid?

          context = Context.new(ct_model: @definition.ct_model, owner: @workflow.owner, workflow_name: @workflow.name,
            time_zone: @workflow.time_zone, preview: @preview)
          @definition.steps.each_with_index { |step, position| run_step(step, position, context) }
          context
        end
      end

      private

      def run_step(step, position, context)
        return record_step(position, step.kind, state: :skipped) if context.halted?

        step_run = record_step(position, step.kind, state: :running, started_at: Time.current)
        output = step.call(context)
        step_run&.update!(state: :succeeded, output:, completed_at: Time.current)
      rescue => e
        step_run&.update!(state: :failed, error_message: Workflows.failure_message(e), completed_at: Time.current)
        raise
      end

      def record_step(position, kind, **attributes)
        @run&.step_runs&.create!(position:, kind:, **attributes)
      end
    end
  end
end
