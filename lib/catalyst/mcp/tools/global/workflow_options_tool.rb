module Catalyst
  module Mcp
    module Tools
      module Global
        # Describes what a workflow over one model may use. The generic workflow_create and workflow_update tools take the
        # result as JSON text in definition_json; workflow_preview shows what it would deliver before it is saved.
        class WorkflowOptionsTool < Base
          tool_name "workflow_options"
          description "Before creating a scheduled workflow (a recurring report), call this for the target model to get " \
            "the step kinds and their settings, the index filters (with types), columns and sort columns a query step " \
            "may use, and the schedule rules. Then call workflow_preview, then the workflow create tool."
          input_schema({
            type: "object",
            properties: {target_model: {type: "string", description: "Catalyst model name, e.g. BlogPost"}},
            required: ["target_model"]
          })
          annotations READ_ONLY_ANNOTATIONS

          class << self
            def visible_to?(granted) = granted.include?(["Catalyst::Workflow", "create"])

            def perform(args, _server_context)
              raise ::Pundit::NotAuthorizedError unless Catalyst::Workflows.available? &&
                Catalyst::Authorization.allowed?("Catalyst::Workflow", Catalyst::Workflow, "create")

              ct_model = Catalyst::Model.find_by(name: args["target_model"].to_s)
              raise ArgumentError, "#{args["target_model"]} is not a Catalyst model" if ct_model.nil?
              raise ::Pundit::NotAuthorizedError unless Catalyst::Authorization.allowed?(ct_model.name, ct_model.ar_model, :index)

              query = Catalyst::Workflows::Steps::Query
              {
                target_model: ct_model.name,
                definition_shape: {target_model: ct_model.name, steps: "[query, optional condition, deliver]"},
                step_kinds: Catalyst::Workflows.step_kinds.transform_values { |kind| {summary: kind.summary, settings: kind.settings_help} },
                filters: query.index_filters(ct_model).map { |name, filter| filter_entry(name, filter) },
                columns: query.index_columns(ct_model),
                sort_columns: query.sort_columns(ct_model),
                schedule: {
                  cron_string: "five fields in the workflow's time zone: minute hour day-of-month month weekday, e.g. \"0 9 * * 4\" is Thursdays 09:00",
                  time_zone: "IANA or Rails name, e.g. Asia/Kolkata; ask the user if unsure",
                  minimum_interval: Catalyst::Workflows::MIN_INTERVAL.inspect
                },
                delivery: "Reports go only to the workflow's owner (the current user), by email or in app."
              }
            end

            private

            def filter_entry(name, filter)
              {name:, type: filter.filter_type, helper_method: filter.helper_method.presence}.compact
            end
          end
        end
      end
    end
  end
end
