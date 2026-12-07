module Catalyst
  module Admin::Workflow
    extend ActiveSupport::Concern

    DATETIME_FORMAT = "%H:%M, %d %b %Y".freeze
    DEFINITION_HELP = "JSON with target_model and steps, for example " \
      '{"target_model": "BlogPost", "steps": [{"kind": "query", "filters": {"status": ["published"]}}, {"kind": "deliver"}]}. ' \
      "Catalyst AI can write this for you.".freeze

    included do
      catalyst do
        actions except: %i[import history]
        display_name "Workflow"
        icon_name "fa-solid fa-diagram-project"
        description "Scheduled reports created by users or Catalyst AI. Each runs as its owner on a cron schedule, " \
          "reads one model through its index filters and delivers the result to the owner."
        policy_scopes [{display_name: "Own Workflows", scope_name: :only_owned}]
        additional_permitted_fields [:definition_json]
        mcp_actions only: %i[list get create update pause_workflow resume_workflow run_workflow_now]

        index do
          filter %i[name], :search, placeholder: "Search"
          filter :status, :single_select, placeholder: "Status"
          filter :next_run_at, :date, placeholder: "Next Run"

          sort column: "next_run_at", display_name: "Next Run", default: true, default_direction: "asc"
          sort column: "last_run_at", display_name: "Last Run"
          sort column: "created_at", display_name: "Created At"

          column :name
          column :status, field_type: :badge, badge_class: Catalyst::Workflow::STATUS_BADGE_CLASS
          column :cron_string, header: "Schedule"
          column :time_zone
          column :next_run_at, field_type: :datetime, format: DATETIME_FORMAT
          column :last_run_state, field_type: :badge, badge_class: Catalyst::WorkflowRun::STATE_BADGE_CLASS, header: "Last Run"
        end

        show page_title: :name do
          tab :profile, "" do
            custom_action name: "pause_workflow", display_name: "Pause", route_type: "member", verb: "patch",
              icon_name: "fa-solid fa-pause", path: ":id/pause_workflow", display_type: :button, display_if: lambda(&:active?),
              success_message: ->(_workflow) { {header: "Workflow paused."} } do
              ::Catalyst::Workflow.find(params[:id]).tap(&:pause!)
            end

            custom_action name: "resume_workflow", display_name: "Resume", route_type: "member", verb: "patch",
              icon_name: "fa-solid fa-play", path: ":id/resume_workflow", display_type: :button,
              display_if: ->(workflow) { !workflow.active? },
              success_message: ->(_workflow) { {header: "Workflow resumed. Missed runs are skipped."} } do
              ::Catalyst::Workflow.find(params[:id]).tap(&:resume!)
            end

            custom_action name: "run_workflow_now", display_name: "Run Now", route_type: "member", verb: "patch",
              icon_name: "fa-solid fa-person-running", path: ":id/run_workflow_now", display_type: :button,
              display_if: ->(workflow) { workflow.current_version_id.present? },
              success_message: ->(_workflow) { {header: "Run queued. Check the Runs tab for the result."} } do
              ::Catalyst::Workflow.find(params[:id]).tap(&:run_now!)
            end

            section "Workflow Details" do
              field :name
              field :description
              field :owner_name, label: "Owner"
              field :status, field_type: :badge, badge_class: Catalyst::Workflow::STATUS_BADGE_CLASS
              field :schedule_description, label: "Schedule"
              field :next_run_at, field_type: :datetime, format: DATETIME_FORMAT
              field :last_run_at, field_type: :datetime, format: DATETIME_FORMAT
              field :failure_streak, label: "Failures In A Row"
              field :created_via
            end

            section "Steps" do
              field :definition_json, label: "Current Definition"
            end

            section "Log Details" do
              field :created_at, field_type: :datetime, format: DATETIME_FORMAT
              field :updated_at, field_type: :datetime, format: DATETIME_FORMAT, label: "Last Updated At"
            end
          end

          tab :runs, "ct_workflow_runs", associated_model: :runs, layout_type: "ct_association_index",
            associated_model_name: "Catalyst::WorkflowRun" do
            column :scheduled_for, field_type: :datetime, format: DATETIME_FORMAT
            column :trigger
            column :state, field_type: :badge, badge_class: Catalyst::WorkflowRun::STATE_BADGE_CLASS
            column :version_number, header: "Version"
            column :duration
            column :output_summary, header: "Result"
          end

          tab :versions, "ct_workflow_versions", associated_model: :versions, layout_type: "ct_association_index",
            associated_model_name: "Catalyst::WorkflowVersion" do
            column :number, header: "Version"
            column :step_summary, header: "Steps"
            column :created_by_name, header: "Created By"
            column :created_at, field_type: :datetime, format: DATETIME_FORMAT
          end
        end

        new page_title: "Add Workflow", page_description: "Schedule a report that runs as you" do
          section "Details" do
            form_field :name, input_type: :string
            form_field :description, input_type: :text
            form_field :cron_string, input_type: :string, label: "Schedule",
              helper_text: "Five-field cron in the time zone below, e.g. 0 9 * * 4 for Thursdays at 9:00"
            form_field :time_zone, input_type: :string, helper_text: "e.g. Asia/Kolkata or UTC"
          end
          section "Steps" do
            form_field :definition_json, input_type: :text, label: "Definition", helper_text: DEFINITION_HELP
          end
        end

        edit page_title: "Edit Workflow", page_description: "Changing the schedule or steps creates a new version" do
          section "Details" do
            form_field :name, input_type: :string
            form_field :description, input_type: :text
            form_field :cron_string, input_type: :string, label: "Schedule",
              helper_text: "Five-field cron in the time zone below, e.g. 0 9 * * 4 for Thursdays at 9:00"
            form_field :time_zone, input_type: :string, helper_text: "e.g. Asia/Kolkata or UTC"
          end
          section "Steps" do
            form_field :definition_json, input_type: :text, label: "Definition", helper_text: DEFINITION_HELP
          end
        end
      end
    end
  end
end
