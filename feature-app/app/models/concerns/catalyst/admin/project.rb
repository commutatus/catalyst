module Catalyst
  module Admin::Project
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: []
        additional_permitted_fields [tasks_attributes: [{deliverable_formats: [], required_checks: [], user_ids: []}]]
        icon_name "fa-regular fa-folder-open"
        description "Projects with every input type and editable tasks."

        index do
          filter [:name, :formatted_id], :search, placeholder: "Search projects"
          filter :status, :multi_select, helper_method: :project_status_options
          column :formatted_id
          column :name
          column :status, field_type: :enum
          column :budget_amount, field_type: :decimal
          column :starts_on, field_type: :date
          column :ends_on, field_type: :date
        end

        show page_title: :name do
          tab :profile, "" do
            section "Project overview" do
              field :formatted_id
              field :name
              field :status, field_type: :enum
              field :team_capacity, field_type: :integer
              field :budget_amount, field_type: :decimal
              field :focus_areas
              field :related_project_ids
              field :compliance_checks
              field :starts_on, field_type: :date
              field :ends_on, field_type: :date
              field :kickoff_at, field_type: :datetime
              field :summary, field_type: :text
              field :objectives, field_type: :rich_text
              field :contact_email, field_type: :link_to_email
              field :contact_phone, field_type: :link_to_phone
              field :notifications_enabled, field_type: :boolean
              field :sponsor_acknowledged, field_type: :boolean
              field :delivery_mode
              field :billing_cycle
              field :theme_color, field_type: :color_picker
              field :intake_reference
              field :reporting_region
              field :review_on, field_type: :date
              field :source_channel
              field :brief, field_type: :attachment
              field :resources, field_type: :attachment
            end
          end
          tab :tasks, "tasks", associated_model: :tasks, associated_model_name: "Task", layout_type: "ct_association_index" do
            column :title
            column :status, field_type: :enum
            column :workstream
            column :assigned_user_names, header: "Assigned users"
            column :due_on, field_type: :date
          end
        end

        new page_title: "Add Project" do
          use_block Catalyst::Admin::Blocks::ProjectPlanning::PROJECT_FORM
        end
        edit page_title: "Edit Project" do
          use_block Catalyst::Admin::Blocks::ProjectPlanning::PROJECT_FORM
        end
        destroy
      end
    end
  end
end
