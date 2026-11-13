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

        # show_on_index adds a button for this dashboard to the Users index page: true or :right (with the other
        # actions), :left (under the title) or :center.
        cm_dashboard :dashboard_user, display_name: "User Dashboard", icon_name: "fa-solid fa-chart-line", show_on_index: true,
          page_title: "User Dashboard", page_description: "User Dashboard" do
          filter %i[email first_name last_name], :search, placeholder: "Search"
          filter :cm_role_id, :single_select, helper_method: :select_options_for_cm_role, placeholder: "Role", display_name: "Role"

          sort column: "updated_at", display_name: "Last Updated At"
          sort column: "created_at", display_name: "Created At", default: true, default_direction: "desc"

          # Headline numbers. A hash with a previous value adds a trend badge and a "vs." line.
          row do
            cm_section "", col_size: 4 do
              metric_card "Total users" do |scope|
                scope.count
              end
            end
            cm_section "", col_size: 4 do
              metric_card "New users", description: "Joined this month" do |scope|
                {value: scope.where(created_at: Time.current.all_month).count,
                 previous: scope.where(created_at: 1.month.ago.all_month).count, period: "last month"}
              end
            end
            cm_section "", col_size: 4 do
              # align: :left (the default), :center or :right.
              metric_card :summary_data, title: "Summary", description: "Summary of the data", align: :center
            end
          end

          row do
            cm_section "", col_size: 8 do
              chart "Signups per month", chart_type: :area, date_format: "%b %Y", chart_attrs: {height: "300px"} do |scope|
                scope.where(created_at: 1.year.ago..).group_by_month(:created_at).count
              end
            end
            cm_section "", col_size: 4 do
              # highlight: draws one bar in colour and mutes the rest.
              chart "Signups by weekday", chart_type: :bar, highlight: :max, animation: {duration: 1500, easing: :cubic_out},
                chart_attrs: {height: "300px"} do |scope|
                scope.group_by_day_of_week(:created_at, format: "%a").count
              end
            end
          end

          row do
            cm_section "", col_size: 8 do
              # A block returns the query result as it is: a two-column group becomes one series per role.
              chart "Signups by role", chart_type: :stacked_bar, date_format: "%b %Y", chart_attrs: {height: "300px"},
                description: "New users per month, stacked by role" do |scope|
                scope.joins(:cm_role).group("cm_roles.name").group_by_month(:created_at).count
              end
            end
            cm_section "", col_size: 4 do
              chart :recent_signup_share, chart_type: :progress_gauge, title: "Joined in the last 30 days", unit: "%",
                chart_attrs: {height: "300px"}
            end
          end

          row do
            cm_section "", col_size: 6 do
              chart "Users by role", chart_type: :donut, animation: false, chart_attrs: {height: "300px"} do |scope|
                scope.joins(:cm_role).group("cm_roles.name").count
              end
            end
            cm_section "", col_size: 6 do
              chart :chart_data, chart_type: :pie_chart, title: "Signups by month", chart_attrs: {height: "300px"}
            end
          end

          row do
            cm_section "Tables" do
              table :recent_activity, title: "Recent Activity", associated_model_name: "User" do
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
              table :recent_activity, title: "Recent Activity", associated_model_name: "User" do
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
              table :recent_activity, title: "Recent Activity", associated_model_name: "User" do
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
              table :recent_activity, title: "Recent Activity", associated_model_name: "User" do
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
            cm_show_section "Insights" do
              chart "Profile completeness (%)", chart_type: :grade_gauge, chart_attrs: {theme: :vintage, height: "280px"} do |user|
                user.profile_completeness
              end
              chart :leave_usage, chart_type: :stacked_horizontal_bar, title: "Leave usage",
                description: "Days used and still available, per leave type", chart_attrs: {theme: :vintage, height: "280px"}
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
