module Catalyst
  module Admin::Blocks
    module ProjectPlanning
      PROJECT_FIELDS = proc do
        form_field :name, input_type: :string, is_required: true
        form_field :status, input_type: :single_select,
          collection: [%w[Planned planned], %w[Active active], %w[Completed completed], %w[Archived archived]]
        form_field :team_capacity, input_type: :integer
        form_field :budget_amount, input_type: :decimal
        form_field :focus_areas, input_type: :multi_select,
          collection: [%w[Discovery discovery], %w[Design design], %w[Delivery delivery], %w[Quality quality]]
        form_field :related_project_ids, input_type: :multi_select, label: "Related projects", placeholder: "Search related projects",
          fetch_config: {model: "Project", scope_name: :planning_options}
        form_field :compliance_checks, input_type: :checkbox_group,
          collection: [%w[Security security], %w[Accessibility accessibility], %w[Privacy privacy]]
        form_field :starts_on, input_type: :date
        form_field :ends_on, input_type: :date
        form_field :kickoff_at, input_type: :datetime
        form_field :summary, input_type: :text
        form_field :objectives, input_type: :rich_text
        form_field :contact_email, input_type: :email
        form_field :contact_phone, input_type: :phone
        form_field :notifications_enabled, input_type: :switch
        form_field :sponsor_acknowledged, input_type: :check_box
        form_field :delivery_mode, input_type: :radio_button, collection: [["Remote", "remote"], ["Hybrid", "hybrid"], ["On site", "on_site"]]
        form_field :billing_cycle, input_type: :radio_button_group,
          collection: [%w[Monthly monthly], %w[Quarterly quarterly], %w[Milestone milestone]]
        form_field :theme_color, input_type: :color_picker
        form_field :brief, input_type: :single_file_upload
        form_field :resources, input_type: :multi_file_upload
        form_field :intake_reference, input_type: :custom_string, default_value: ->(record) { record.intake_reference }
        form_field :reporting_region, input_type: :custom_single_select, default_value: ->(record) { record.reporting_region },
          collection: [["Americas", "americas"], ["Europe", "europe"], ["Asia Pacific", "asia_pacific"]]
        form_field :review_on, input_type: :custom_date, default_value: ->(record) { record.review_on }
        form_field :source_channel, input_type: :hidden
      end

      TASK_FIELDS = proc do
        form_field :title, input_type: :string, is_required: true
        form_field :status, input_type: :single_select,
          collection: [["Backlog", "backlog"], ["In progress", "in_progress"], ["Blocked", "blocked"], ["Done", "done"]], unique: true
        form_field :workstream, input_type: :single_select, unique: true,
          collection: [%w[Research research], %w[Design design], %w[Engineering engineering], %w[Testing testing], %w[Release release]],
          helper_text: "Each task in this project has a different workstream."
        form_field :deliverable_formats, input_type: :multi_select, unique: true,
          collection: [["Report", "report"], ["Prototype", "prototype"], ["API specification", "api_specification"], ["Release notes", "release_notes"], ["Checklist", "checklist"]]
        form_field :user_ids, input_type: :multi_select, label: "Assigned users", placeholder: "Search assigned users", unique: true,
          fetch_config: {model: "User", scope_name: :task_assignment_options, title_method: :full_name},
          helper_text: "Search users; each user can be selected once across this project's task rows."
        form_field :effort_points, input_type: :integer
        form_field :estimated_hours, input_type: :decimal
        form_field :required_checks, input_type: :checkbox_group,
          collection: [["Peer review", "peer_review"], ["Automated tests", "automated_tests"], ["Documentation", "documentation"]]
        form_field :starts_on, input_type: :date
        form_field :due_on, input_type: :date
        form_field :reminder_at, input_type: :datetime
        form_field :instructions, input_type: :text
        form_field :acceptance_criteria, input_type: :rich_text
        form_field :notification_email, input_type: :email
        form_field :escalation_phone, input_type: :phone
        form_field :is_billable, input_type: :switch
        form_field :approval_required, input_type: :check_box
        form_field :priority, input_type: :radio_button, collection: [%w[Low low], %w[Normal normal], %w[High high]]
        form_field :execution_mode, input_type: :radio_button_group,
          collection: [%w[Independent independent], %w[Paired paired], %w[Team team]]
        form_field :label_color, input_type: :color_picker
        form_field :specification, input_type: :single_file_upload
        form_field :evidence_files, input_type: :multi_file_upload
        form_field :external_ticket, input_type: :custom_string, default_value: ->(record) { record.external_ticket }
        form_field :support_window, input_type: :custom_single_select, default_value: ->(record) { record.support_window },
          collection: [["Business hours", "business_hours"], ["Extended hours", "extended_hours"], ["Around the clock", "around_the_clock"]]
        form_field :follow_up_on, input_type: :custom_date, default_value: ->(record) { record.follow_up_on }
        form_field :capture_source, input_type: :hidden
      end

      PROJECT_FORM = proc do
        section "Project details" do
          use_block Catalyst::Admin::Blocks::ProjectPlanning::PROJECT_FIELDS
        end
        section "Tasks" do
          nested_form_field :tasks, display_type: :card, submit_text: "+ Add Task",
            is_positionable: ->(_) { true } do
            use_block Catalyst::Admin::Blocks::ProjectPlanning::TASK_FIELDS
          end
        end
      end

      TASK_FORM = proc do
        section "Project" do
          form_field :project_id, input_type: :single_select, fetch_config: {model: "Project", scope_name: :planning_options}
        end
        section "Task details" do
          use_block Catalyst::Admin::Blocks::ProjectPlanning::TASK_FIELDS
        end
      end
    end
  end
end
