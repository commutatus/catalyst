module CmAdmin
  module EmployeeLeaveBalance
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions only: []
        policy_scopes [{scope_name: "user_only", display_name: "User Only"}]
        cm_index do
          page_title "User Leave Balances"
          filter :leave_type_id, :single_select, helper_method: :select_options_for_leave_type
          filter :created_at, :date, placeholder: "Created at"
          filter :updated_at, :date, placeholder: "Updated at"
          column :user_full_name, header: "User"
          column :leave_type_name, header: "Leave Type"
          column :calendar_year_name, header: "Calendar Year"
          column :total_credited, header: "Total Credited"
          column :used_leaves, header: "Used Leaves"
          column :available_balance, header: "Available Leaves"
        end

        cm_show page_title: :leave_type_name do
          cm_section "User Leave Balance" do
            field :user_full_name, label: "User"
            field :leave_type_name, label: "Leave Type"
            field :calendar_year_name, label: "Calendar Year"
            field :total_credited, label: "Total Credited"
            field :used_leaves, label: "Used Leaves"
            field :available_balance, label: "Available Leaves"
          end
          cm_section "Log Details" do
            field :created_at, field_type: :date, format: "%d %b, %Y"
            field :updated_at, field_type: :date, format: "%d %b, %Y", label: "Last Updated At"
          end
        end

        cm_new page_title: "Add User Leave Balance" do
          cm_section "User Leave Balance" do
            form_field :user_id, input_type: :single_select, helper_method: :select_options_for_user
            form_field :leave_type_id, input_type: :single_select, helper_method: :select_options_for_leave_type
            form_field :calendar_year_id, input_type: :single_select, helper_method: :select_options_for_calendar_year
            form_field :total_credited, input_type: :decimal
          end
        end

        cm_edit page_title: "Edit User Leave Balance" do
          cm_section "User Leave Balance" do
            form_field :leave_type_id, input_type: :single_select,
              helper_method: :select_options_for_leave_type, disabled: ->(_) { true }
            form_field :calendar_year_id, input_type: :single_select,
              helper_method: :select_options_for_calendar_year, disabled: ->(_) { true }
            form_field :total_credited, input_type: :decimal
          end
        end
      end
    end
  end
end
