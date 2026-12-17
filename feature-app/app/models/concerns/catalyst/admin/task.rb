module Catalyst
  module Admin::Task
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: []
        additional_permitted_fields [user_ids: []]
        icon_name "fa-regular fa-list-check"
        description "Task field examples with many-to-many user assignments."

        index do
          eager_load_associations %i[project users]
          filter [:title, :formatted_id], :search, placeholder: "Search tasks"
          filter :status, :multi_select, helper_method: :task_status_options
          filter :project_id, :single_select, fetch_config: {model: "Project", scope_name: :planning_options}
          column :formatted_id
          column :title
          column :name, field_type: :association, association_name: "project", association_type: "belongs_to", header: "Project"
          column :status, field_type: :enum
          column :workstream
          column :assigned_user_names, header: "Assigned users"
          column :due_on, field_type: :date
        end

        show page_title: :title do
          tab :profile, "" do
            section "Task overview" do
              field :formatted_id
              field :title
              field :name, field_type: :association, association_name: "project", association_type: "belongs_to", label: "Project"
              field :status, field_type: :enum
              field :workstream
              field :deliverable_formats
              field :assigned_user_names, label: "Assigned users"
              field :effort_points, field_type: :integer
              field :estimated_hours, field_type: :decimal
              field :required_checks
              field :starts_on, field_type: :date
              field :due_on, field_type: :date
              field :reminder_at, field_type: :datetime
              field :instructions, field_type: :text
              field :acceptance_criteria, field_type: :rich_text
              field :notification_email, field_type: :link_to_email
              field :escalation_phone, field_type: :link_to_phone
              field :is_billable, field_type: :boolean
              field :approval_required, field_type: :boolean
              field :priority
              field :execution_mode
              field :label_color, field_type: :color_picker
              field :external_ticket
              field :support_window
              field :follow_up_on, field_type: :date
              field :capture_source
              field :specification, field_type: :attachment
              field :evidence_files, field_type: :attachment
            end
          end
          tab :assigned_users, "users", associated_model: :users, associated_model_name: "User", layout_type: "ct_association_index" do
            column :full_name
            column :email
          end
        end

        new page_title: "Add Task" do
          use_block Catalyst::Admin::Blocks::ProjectPlanning::TASK_FORM
        end
        edit page_title: "Edit Task" do
          use_block Catalyst::Admin::Blocks::ProjectPlanning::TASK_FORM
        end
        destroy
      end
    end
  end
end
