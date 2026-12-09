# frozen_string_literal: true

module Catalyst
  module Admin::ScheduledQuery
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {disabled: "ct-badge-yellow", processing: "ct-badge-orange", success: "ct-badge-green", scheduled: "ct-badge-gray",
                        active: "ct-badge-green", failed: "ct-badge-red"}.freeze

    # MCP tool descriptions end with "Scheduled Query is defined as <DESCRIPTION>".
    DESCRIPTION = <<~TEXT
      a job that runs a fixed chain of tools on a timetable, with no AI involved when it runs. Use it when the user wants
      something to happen regularly ("every morning", "each Monday", "on the 1st of the month").

      How a run works:
      - At each time in cron_string (app time zone), the steps run in order as the user who created the query, with that
        user's permissions. A step can only use tools its creator can use.
      - The first failing step stops the run. Every run is kept in the query's Logs tab with each step's result.
      - Runs send no notifications. Nothing is emailed unless a step is send_email or file_export_create.
      - A paused query (status disabled) does not run until it is enabled again.

      Before creating one:
      - Call scheduled_query_list first; if a query already does this, update it instead of adding another.
      - Run each read step once yourself with the same arguments to check it returns what the user expects.
      - Confirm the schedule (and any cc recipients) with the user in plain words, e.g. "every weekday at 9:00".
    TEXT

    STEPS_HELP = <<~TEXT
      Tools to run in order, as [{"tool": "...", "arguments": {...}}], 1 to 5 steps. Allowed tools:
      - a read-only list, get or aggregate tool, e.g. user_list. A list step returns one page (up to 100 records).
      - file_export_create: emails the creator (and any cc users) an Excel file of every matching record (use it when they want everything).
      - send_email: emails the creator; add other app users with cc.
      Arguments can use earlier results: {{steps.1.pagination.total_count}} (a value), {{steps.1.data.0.email}} (one field)
      or {{steps.1.data}} (the whole list, one line per record). N counts from 1.
      E.g. [{"tool": "user_list", "arguments": {"filters": {"ct_role_id": "1"}}},
            {"tool": "send_email", "arguments": {"subject": "{{steps.1.pagination.total_count}} admin users", "body": "{{steps.1.data}}"}}]
    TEXT

    WORKFLOW_HELP = <<~TEXT
      Mermaid flowchart shown on the query's page that explains, in plain language, what happens on each run. Write it for
      a non-technical reader: no tool names, JSON, field names or IDs.
      - Start with "flowchart LR" (or "flowchart TD" when it branches). Other diagram types are not drawn.
      - Do not add the schedule: the page puts an "Every day at 09:00" box in front of the first node of your first arrow.
      - One node per step the user would recognise, 2 to 5 in all, with short verb-first labels in double quotes,
        e.g. A["Finds admin users"] --> B["Emails you the list"].
      - A label can have a bold title, an icon and a small second line:
        A["fa:fa-users <b>Finds admin users</b><br><small>Role: Admin</small>"]. Icons are Font Awesome names, e.g.
        fa:fa-users, fa:fa-filter, fa:fa-envelope, fa:fa-file-excel.
      - Shapes: A["..."] box, A(["..."]) pill, A{"..."} decision with labelled arrows, e.g. A -->|Yes| B.
      - Colours: add a line "class A success" using neutral, info, success, warning, danger or muted
        (e.g. info for reading data, success for the final email).
      - Name nodes A, B, C...; the IDs S0, S1... and e0, e1... belong to the page.
    TEXT

    # Shared by the new and edit forms, which are also the inputs of the scheduled_query_create/update MCP tools.
    FORM_FIELDS = proc do
      form_field :name, input_type: :string
      form_field :steps_json, input_type: :text, label: "Steps (JSON)", helper_text: STEPS_HELP
      form_field :cron_string, input_type: :string,
        helper_text: "Cron expression in the app time zone, e.g. 0 9 * * * (every day at 9:00), 0 9 * * 1-5 (weekdays) or @daily"
      form_field :workflow, input_type: :text, is_required: true, helper_text: WORKFLOW_HELP
    end

    included do
      catalyst do
        actions except: %i[import]
        display_name "Scheduled Query"
        description DESCRIPTION
        icon_name "fa-solid fa-clock"
        mcp_actions only: %i[list get create update]

        index do
          filter %i[], :search, placeholder: "Search"
          filter :status, :single_select, placeholder: "Status"
          filter :last_run_at, :date, placeholder: "Last Run At"
          filter :last_run_status, :single_select, placeholder: "Last Run Status", filter_with: :filter_last_run_status

          sort column: "name", display_name: "Name"
          sort column: "updated_at", display_name: "Updated At"
          sort column: "last_run_at", display_name: "Last Run At", default: true, default_direction: "desc"
          sort column: "created_at", display_name: "Created At"

          column :name
          column :tool_names, header: "Steps"
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR, header: "Query Status"
          column :next_run_at, field_type: :datetime, format: "%H:%M, %d %b, %Y %Z", header: "Next Run"
          column :last_run_status, field_type: :badge, badge_class: STATUS_TAG_COLOR, header: "Run Status"
          column :last_run_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y %Z"
        end

        show page_title: :name do
          tab :profile, "" do
            show_section "Workflow", partial: "catalyst/scheduled_query_workflow"

            custom_action name: "disable_query", display_name: "Disable Query", route_type: "member", verb: "patch",
              icon_name: "fa-solid fa-ban", path: ":id/disable_query", display_type: :button, display_if: lambda(&:active?) do
              ::Catalyst::ScheduledQuery.find(params[:id]).tap(&:disabled!)
            end

            custom_action name: "enable_query", display_name: "Enable Query", route_type: "member", verb: "patch",
              icon_name: "fa-solid fa-play", path: ":id/enable_query", display_type: :button, display_if: lambda(&:disabled?) do
              ::Catalyst::ScheduledQuery.find(params[:id]).tap(&:active!)
            end

            custom_action name: "execute_query", display_name: "Execute Query", route_type: "member", verb: "patch",
              icon_name: "fa-solid fa-person-running", path: ":id/execute_query", display_type: :button, display_if: lambda(&:active?) do
              ::Catalyst::ScheduledQuery.find(params[:id]).tap(&:execute_job)
            end

            show_section "Scheduled Query Details" do
              field :name
              field :tool_names, label: "Steps"
              field :steps_json, label: "Steps (JSON)"
              field :cron_description, label: "Schedule"
              field :next_run_at, field_type: :datetime, format: "%H:%M, %d %b, %Y %Z", label: "Next Run"
              field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR, label: "Query Status"
              field :last_run_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y %Z"
              field :last_run_status, field_type: :badge, badge_class: STATUS_TAG_COLOR, display_if: ->(record) { record.last_run_log.present? }
              field :last_run_output, display_if: ->(record) { record.last_run_log.present? }
            end

            show_section "Log Details" do
              field :created_at, field_type: :date, format: "%d %b, %Y"
              field :updated_at, field_type: :date, format: "%d %b, %Y", label: "Last Updated At"
            end
          end

          tab :logs, "ct_scheduled_query_logs", associated_model: :scheduled_query_logs, layout_type: "ct_association_index",
            associated_model_name: "Catalyst::ScheduledQueryLog" do
            column :started_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y %Z"
            column :completed_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y %Z"
            column :duration, header: "Duration", custom_method: :duration
            column :status, field_type: :badge, header: "Status", badge_class: STATUS_TAG_COLOR
            column :scheduled_query_link, field_type: :link, header: "Logs", link_text: "View Logs"
          end
        end

        # Queries are created and edited through Catalyst AI (MCP), so both forms are hidden in the UI.
        new page_title: "Add Scheduled Query", page_description: "Enter all details to add Scheduled Query",
          allow_create_action: -> { false } do
          section "Details", &FORM_FIELDS
        end

        edit page_title: "Edit Scheduled Query", page_description: "Enter all details to edit Scheduled Query",
          display_if: ->(_record) { false } do
          section "Details", &FORM_FIELDS
        end

        additional_permitted_fields %i[steps_json]
      end
    end
  end
end
