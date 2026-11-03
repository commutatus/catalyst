module CmAdmin
  module User
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {active: "cm-badge-green", disabled: "cm-badge-red"}.freeze
    included do
      cm_admin do
        actions only: []
        icon_name "fa fa-user"
        policy_scopes [{scope_name: "admin_role", display_name: "Admin Role Only"}]
        mcp_actions
        cm_index do
          filter %i[email first_name last_name], :search, placeholder: "Search"
          filter :cm_role_id, :single_select, helper_method: :select_options_for_cm_role, placeholder: "Role", display_name: "Role"

          sort column: "updated_at", display_name: "Last Updated At"
          sort column: "created_at", display_name: "Created At", default: true, default_direction: "desc"

          column :full_name
          column :email
          column :cm_role_name, header: "Role"
          column :created_at, field_type: :date
          column :updated_at, field_type: :date, header: "Last Updated At"
        end

        cm_dashboard :dashboard_user, display_name: "User Dashboard", page_title: "User Dashboard", page_description: "User Dashboard" do
          filter %i[email first_name last_name], :search, placeholder: "Search"
          filter :cm_role_id, :single_select, helper_method: :select_options_for_cm_role, placeholder: "Role", display_name: "Role"

          sort column: "updated_at", display_name: "Last Updated At"
          sort column: "created_at", display_name: "Created At", default: true, default_direction: "desc"

          row do
            cm_section "Charts" do
              chart :chart_data, chart_type: :pie_chart, x_label: "Month", y_label: "Count"
            end
            cm_section "Metrics" do
              metric_card :summary_data, title: "Summary", description: "Summary of the data"
            end
          end

          row do
            cm_section "Tables" do
              table "Recent Activity", associated_model_name: "User" do
                column :full_name
                column :email
                column :cm_role_name, header: "Role"
                column :created_at, field_type: :date
                column :updated_at, field_type: :date, header: "Last Updated At"
              end
            end
          end

          row do
            cm_section "Tables 2" do
              table "Recent Activity", associated_model_name: "User" do
                column :full_name
                column :email
                column :cm_role_name, header: "Role"
                column :created_at, field_type: :date
                column :updated_at, field_type: :date, header: "Last Updated At"
              end
            end
          end
        end

        cm_dashboard :dashboard_admin, display_name: "Admin Dashboard", page_title: "Admin Dashboard",
          page_description: "Admin Dashboard" do
          filter %i[email first_name last_name], :search, placeholder: "Search"
          filter :cm_role_id, :single_select, helper_method: :select_options_for_cm_role, placeholder: "Role", display_name: "Role"

          sort column: "updated_at", display_name: "Last Updated At"
          sort column: "created_at", display_name: "Created At", default: true, default_direction: "desc"

          row do
            cm_section "Charts" do
              chart :chart_data, chart_type: :pie_chart, x_label: "Month", y_label: "Count"
            end
            cm_section "Metrics" do
              metric_card :summary_data, title: "Summary", description: "Summary of the data"
            end
          end

          row do
            cm_section "Tables" do
              table "Recent Activity", associated_model_name: "User" do
                column :full_name
                column :email
                column :cm_role_name, header: "Role"
                column :created_at, field_type: :date
                column :updated_at, field_type: :date, header: "Last Updated At"
              end
            end
          end

          row do
            cm_section "Tables 2" do
              table "Recent Activity", associated_model_name: "User" do
                column :full_name
                column :email
                column :cm_role_name, header: "Role"
                column :created_at, field_type: :date
                column :updated_at, field_type: :date, header: "Last Updated At"
              end
            end
          end
        end

        cm_show page_title: :full_name do
          tab :profile, "" do
            cm_show_section "User Details" do
              field :first_name
              field :last_name
              field :email
              field :cm_role_name, label: "Role"
            end
            cm_show_section "Log Details" do
              field :created_at, field_type: :date
              field :updated_at, field_type: :date, label: "Last Updated At"
            end
          end

          tab :user_tokens, "user_tokens", associated_model: :user_pat_tokens, layout_type: "cm_association_index" do
            column :token
            column :token_type_display, header: "Token Type"
            column :status, field_type: :badge, badge_class: CmAdmin::ApiToken::STATUS_TAG_COLOR
            column :expires_at
            column :created_at
          end

          tab :leave_balances, "employee_leave_balances", associated_model: :employee_leave_balances,
            layout_type: "cm_association_index", associated_model_name: "EmployeeLeaveBalance" do
            column :leave_type_name, header: "Leave Type"
            column :calendar_year_name, header: "Calendar Year"
            column :total_credited, header: "Total Credited"
            column :used_leaves, header: "Used Leaves"
            column :available_balance, header: "Available Leaves"
          end
        end

        cm_new display_name: "Add User", page_title: "Add User", page_description: "Enter all details to add User" do
          cm_section "Details" do
            form_field :first_name, input_type: :string
            form_field :last_name, input_type: :string
            form_field :email, input_type: :string
            form_field :cm_role_id, input_type: :single_select, helper_method: :select_options_for_cm_role,
              label: "Role", placeholder: "Select Role"
          end
        end

        cm_edit page_title: "Edit User", page_description: "Enter all details to edit User" do
          cm_section "Details" do
            form_field :first_name, input_type: :string
            form_field :last_name, input_type: :string
            form_field :email, input_type: :string
            form_field :cm_role_id, input_type: :single_select, helper_method: :select_options_for_cm_role,
              label: "Role", placeholder: "Select Role"
          end
        end
      end
    end
  end
end
