module Catalyst
  module Admin::User
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {active: "ct-badge-green", disabled: "ct-badge-red"}.freeze
    included do
      catalyst do
        actions only: []
        icon_name "fa fa-user"
        policy_scopes [{scope_name: "admin_role", display_name: "Admin Role Only"}]
        mcp_actions
        index do
          filter %i[email first_name last_name], :search, placeholder: "Search"
          filter :ct_role_id, :single_select, helper_method: :select_options_for_ct_role, placeholder: "Role", display_name: "Role"

          sort column: "updated_at", display_name: "Last Updated At"
          sort column: "created_at", display_name: "Created At", default: true, default_direction: "desc"

          column :full_name
          column :email
          column :ct_role_name, header: "Role"
          column :created_at, field_type: :date
          column :updated_at, field_type: :date, header: "Last Updated At"
        end

        # show_on_index: true adds a button for this dashboard to the Users index page, with the other actions.
        dashboard :dashboard_user, display_name: "User Dashboard", icon_name: "fa-solid fa-chart-line", show_on_index: true,
          page_title: "User Dashboard", page_description: "User Dashboard" do
          filter %i[email first_name last_name], :search, placeholder: "Search"
          filter :ct_role_id, :single_select, helper_method: :select_options_for_ct_role, placeholder: "Role", display_name: "Role"

          # Each dashboard has its own sort options.
          # standard:disable Catalyst/SortOptions
          sort column: "updated_at", display_name: "Last Updated At"
          sort column: "created_at", display_name: "Created At", default: true, default_direction: "desc"
          # standard:enable Catalyst/SortOptions

          # Headline numbers. A hash with a previous value adds a trend badge and a "vs." line.
          row do
            section "", col_size: 4 do
              metric_card "Total users" do |scope|
                scope.count
              end
            end
            section "", col_size: 4 do
              metric_card "New users", description: "Joined this month" do |scope|
                {value: scope.where(created_at: Time.current.all_month).count,
                 previous: scope.where(created_at: 1.month.ago.all_month).count, period: "last month"}
              end
            end
            section "", col_size: 4 do
              # align: :left (the default), :center or :right.
              metric_card :summary_data, title: "Summary", description: "Summary of the data", align: :center
            end
          end

          row do
            section "Dynamic widgets", dynamic_fields: lambda { |_scope, _assoc_record|
              metric_card "Dynamic total" do |records|
                records.count
              end
            }
          end

          row do
            section "", col_size: 8 do
              chart "Signups per month", chart_type: :area, date_format: "%b %Y", chart_attrs: {height: "300px"} do |scope|
                scope.where(created_at: 1.year.ago..).group_by_month(:created_at).count
              end
            end
            section "", col_size: 4 do
              # highlight: draws one bar in colour and mutes the rest.
              chart "Signups by weekday", chart_type: :bar, highlight: :max, animation: {duration: 1500, easing: :cubic_out},
                chart_attrs: {height: "300px"} do |scope|
                scope.group_by_day_of_week(:created_at, format: "%a").count
              end
            end
          end

          row do
            section "", col_size: 8 do
              # A block returns the query result as it is: a two-column group becomes one series per role.
              chart "Signups by role", chart_type: :stacked_bar, date_format: "%b %Y", chart_attrs: {height: "300px"},
                description: "New users per month, stacked by role" do |scope|
                scope.joins(:ct_role).group("ct_roles.name").group_by_month(:created_at).count
              end
            end
            section "", col_size: 4 do
              chart :recent_signup_share, chart_type: :progress_gauge, title: "Joined in the last 30 days", unit: "%",
                chart_attrs: {height: "300px"}
            end
          end

          row do
            section "", col_size: 6 do
              chart "Users by role", chart_type: :donut, animation: false, chart_attrs: {height: "300px"} do |scope|
                scope.joins(:ct_role).group("ct_roles.name").count
              end
            end
            section "", col_size: 6 do
              chart :chart_data, chart_type: :pie_chart, title: "Signups by month", chart_attrs: {height: "300px"}
            end
          end

          row do
            section "Tables" do
              table :recent_activity, title: "Recent Activity", associated_model_name: "User" do
                column :full_name
                column :email
                column :ct_role_name, header: "Role"
                column :created_at, field_type: :date
                column :updated_at, field_type: :date, header: "Last Updated At"
              end
            end
          end

          row do
            section "Tables 2" do
              table :recent_activity, title: "Recent Activity", associated_model_name: "User" do
                column :full_name
                column :email
                column :ct_role_name, header: "Role"
                column :created_at, field_type: :date
                column :updated_at, field_type: :date, header: "Last Updated At"
              end
            end
          end
        end

        dashboard :dashboard_admin, display_name: "Admin Dashboard", page_title: "Admin Dashboard",
          page_description: "Admin Dashboard" do
          filter %i[email first_name last_name], :search, placeholder: "Search"
          filter :ct_role_id, :single_select, helper_method: :select_options_for_ct_role, placeholder: "Role", display_name: "Role"

          # Each dashboard has its own sort options.
          # standard:disable Catalyst/SortOptions
          sort column: "updated_at", display_name: "Last Updated At"
          sort column: "created_at", display_name: "Created At", default: true, default_direction: "desc"
          # standard:enable Catalyst/SortOptions

          row do
            section "Charts" do
              chart :chart_data, chart_type: :pie_chart, x_label: "Month", y_label: "Count"
            end
            section "Metrics" do
              metric_card :summary_data, title: "Summary", description: "Summary of the data"
            end
          end

          row do
            section "Tables" do
              table :recent_activity, title: "Recent Activity", associated_model_name: "User" do
                column :full_name
                column :email
                column :ct_role_name, header: "Role"
                column :created_at, field_type: :date
                column :updated_at, field_type: :date, header: "Last Updated At"
              end
            end
          end

          row do
            section "Tables 2" do
              table :recent_activity, title: "Recent Activity", associated_model_name: "User" do
                column :full_name
                column :email
                column :ct_role_name, header: "Role"
                column :created_at, field_type: :date
                column :updated_at, field_type: :date, header: "Last Updated At"
              end
            end
          end
        end

        show page_title: :full_name do
          tab :profile, "" do
            section "User Details" do
              field :first_name
              field :last_name
              field :email
              field :ct_role_name, label: "Role"
            end
            section "Log Details" do
              field :created_at, field_type: :date
              field :updated_at, field_type: :date, label: "Last Updated At"
            end
            section "Insights" do
              chart "Profile completeness (%)", chart_type: :grade_gauge, chart_attrs: {height: "280px"} do |user|
                user.profile_completeness
              end
              chart :leave_usage, chart_type: :stacked_horizontal_bar, title: "Leave usage",
                description: "Days used and still available, per leave type", chart_attrs: {height: "280px"}
            end
          end

          tab :user_tokens, "user_tokens", associated_model: :user_pat_tokens, layout_type: "ct_association_index" do
            column :token_prefix
            column :token_type_display, header: "Token Type"
            column :status, field_type: :badge, badge_class: Catalyst::Admin::ApiToken::STATUS_TAG_COLOR
            column :expires_at
            column :created_at
          end

          tab :leave_balances, "employee_leave_balances", associated_model: :employee_leave_balances,
            layout_type: "ct_association_index", associated_model_name: "EmployeeLeaveBalance" do
            column :leave_type_name, header: "Leave Type"
            column :calendar_year_name, header: "Calendar Year"
            column :total_credited, header: "Total Credited", inline_edit: true
            column :used_leaves, header: "Used Leaves"
            column :available_balance, header: "Available Leaves"
          end
        end

        new display_name: "Add User", page_title: "Add User", page_description: "Enter all details to add User" do
          section "Details" do
            form_field :first_name, input_type: :string
            form_field :last_name, input_type: :string
            form_field :email, input_type: :string
            form_field :ct_role_id, input_type: :single_select, helper_method: :select_options_for_ct_role,
              label: "Role", placeholder: "Select Role"
          end
        end

        edit page_title: "Edit User", page_description: "Enter all details to edit User" do
          section "Details" do
            form_field :first_name, input_type: :string
            form_field :last_name, input_type: :string
            form_field :email, input_type: :string
            form_field :ct_role_id, input_type: :single_select, helper_method: :select_options_for_ct_role,
              label: "Role", placeholder: "Select Role"
          end
        end
      end
    end
  end
end
