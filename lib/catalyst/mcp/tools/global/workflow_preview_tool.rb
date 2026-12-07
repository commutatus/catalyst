module Catalyst
  module Mcp
    module Tools
      module Global
        # Runs a workflow definition now without saving or delivering anything, so the user can confirm what the
        # scheduled report will contain and when it will arrive before approving the create tool.
        class WorkflowPreviewTool < Base
          SAMPLE_ROWS = 5
          UPCOMING_RUNS = 3

          tool_name "workflow_preview"
          description "Dry-runs a workflow definition as the current user: validates it, runs its query now and returns " \
            "the matching count, a few sample rows, what would be delivered to whom, and the next run times. Nothing is " \
            "saved or sent. Show the result to the user before calling the workflow create tool."
          input_schema({
            type: "object",
            properties: {
              name: {type: "string", description: "Workflow name, used as the default subject"},
              cron_string: {type: "string", description: "Five-field cron expression, e.g. 0 9 * * 4"},
              time_zone: {type: "string", description: "Time zone, e.g. Asia/Kolkata"},
              definition_json: {type: "string", description: "The definition as JSON text, as for the create tool"}
            },
            required: %w[cron_string time_zone definition_json]
          })
          annotations READ_ONLY_ANNOTATIONS

          class << self
            def visible_to?(granted) = granted.include?(["Catalyst::Workflow", "create"])

            def perform(args, _server_context)
              raise ::Pundit::NotAuthorizedError unless Catalyst::Workflows.available? &&
                Catalyst::Authorization.allowed?("Catalyst::Workflow", Catalyst::Workflow, "create")

              workflow = Catalyst::Workflow.new(name: args["name"].presence || "Workflow preview", owner: ::Current.user,
                cron_string: args["cron_string"], time_zone: args["time_zone"], definition_json: args["definition_json"])
              return {valid: false, errors: workflow.errors.full_messages} unless workflow.valid?

              context = Catalyst::Workflows::Runner.preview(workflow)
              {
                valid: true,
                schedule: workflow.cron_string,
                time_zone: workflow.time_zone,
                next_runs: workflow.schedule.upcoming(UPCOMING_RUNS).map(&:iso8601),
                total_count: context.total_count,
                sample_rows: context.rows.first(SAMPLE_ROWS).map(&:values),
                would_skip: context.halt_reason,
                deliveries: context.deliveries
              }.compact
            end
          end
        end
      end
    end
  end
end
