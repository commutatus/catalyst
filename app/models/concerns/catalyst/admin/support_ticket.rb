module Catalyst
  module Admin::SupportTicket
    extend ActiveSupport::Concern

    PLATFORM_STATUS_TAG_COLOR = {
      submitted: "ct-badge-blue",
      in_progress: "ct-badge-yellow",
      waiting_for_your_response: "ct-badge-orange",
      resolved: "ct-badge-purple",
      closed: "ct-badge-green"
    }.freeze
    BRIDGE_STATUS_TAG_COLOR = {
      new_ticket: "ct-badge-blue",
      investigating: "ct-badge-yellow",
      waiting_for_info: "ct-badge-orange",
      resolved_ticket: "ct-badge-purple",
      done: "ct-badge-green"
    }.freeze
    PRIORITY_TAG_COLOR = {
      low: "ct-badge-blue",
      medium: "ct-badge-yellow",
      high: "ct-badge-orange",
      critical: "ct-badge-red"
    }.freeze
    TASK_STATUS_TAG_CLASS = {unassigned: "ct-badge-gray", to_do: "ct-badge-blue", in_progress: "ct-badge-yellow",
                             pr_review: "ct-badge-orange", staging: "ct-badge-purple", beta: "ct-badge-cyan",
                             completed: "ct-badge-green"}.freeze
    TASK_PRIORITY_TAG_CLASS = {low: "ct-badge-blue", medium: "ct-badge-yellow", high: "ct-badge-orange"}.freeze
    TASK_INVOICE_STATUS_TAG_CLASS = {not_to_be_invoiced: "ct-badge-gray", not_ready: "ct-badge-blue",
                                     ready_for_invoicing: "ct-badge-yellow", invoiced: "ct-badge-green"}.freeze

    included do
      catalyst do
        bridge_platform = ::Catalyst.bridge_platform?

        actions only: []
        icon_name "fa fa-life-ring"
        display_name "Support Ticket"
        comments_tab mentions_model: ::Catalyst.config.user_class, position: 1, default_scopes: %i[active]

        policy_scopes [
          {scope_name: "by_current_user", display_name: "User Only"},
          {scope_name: "assigned_to_employee", display_name: "Assignee Only"}
        ]

        index do
          page_title "Support Tickets"
          filter :search_query, :search, placeholder: "Search", filter_with: :search_query
          if bridge_platform
            filter :assignee_filter, :multi_select, display_name: "Assignees", helper_method: :employee_list_for_select,
              filter_with: :assignee_filter, active_by_default: true
            filter :project_filter, :multi_select, display_name: "Projects", helper_method: :installation_list_for_select,
              filter_with: :project_filter, active_by_default: true
          end
          filter :updated_at, :date, placeholder: "Updated at"

          if bridge_platform
            action_group "Status", icon_name: "fa-light fa-arrow-progress" do
              custom_action name: "investigating", route_type: "member", verb: "post", path: ":id/investigating",
                display_type: :button, icon_name: "fa-solid fa-magnifying-glass",
                display_if: ->(obj) { obj.bridge_status != "investigating" } do
                ticket = ::Catalyst::SupportTicket.find(params[:id])
                ticket.move_to_investigating
                ticket
              end
              custom_action name: "waiting_for_info", route_type: "member", verb: "post", path: ":id/waiting_for_info",
                display_type: :button, icon_name: "fa-solid fa-solid fa-pause",
                display_if: ->(obj) { obj.bridge_status != "waiting_for_info" } do
                ticket = ::Catalyst::SupportTicket.find(params[:id])
                ticket.move_to_waiting_for_info
                ticket
              end
              custom_action name: "resolved", route_type: "member", verb: "post", path: ":id/resolved",
                display_type: :button, icon_name: "fa-regular fa-circle-check",
                display_if: ->(obj) { obj.bridge_status != "resolved_ticket" } do
                ticket = ::Catalyst::SupportTicket.find(params[:id])
                ticket.move_to_resolved
                ticket
              end
              custom_action name: "done", route_type: "member", verb: "post", path: ":id/done",
                display_type: :button, icon_name: "fa-solid fa-circle-check",
                display_if: ->(obj) { obj.bridge_status != "done" } do
                ticket = ::Catalyst::SupportTicket.find(params[:id])
                ticket.move_to_done
                ticket
              end
            end
          end

          column :id
          column :name
          unless bridge_platform
            column :platform_status, field_type: :badge, badge_class: PLATFORM_STATUS_TAG_COLOR, header: "Status"
          end
          column :priority, field_type: :badge, badge_class: PRIORITY_TAG_COLOR, header: "Priority"
          if bridge_platform
            column :bridge_status, field_type: :badge, badge_class: BRIDGE_STATUS_TAG_COLOR
            column :assignee_names, header: "Assignees"
            column :catalyst_installation_installation_name, header: "Project"
          end
          column :created_by_name, header: "Created By"
          column :created_at, field_type: :date, format: "%d %b, %Y"
        end

        show page_title: :name do
          if bridge_platform
            custom_action name: "assignee_update", display_name: "Assignee", verb: "post", route_type: "member", # rubocop:disable Catalyst/BlockContext
              icon_name: "fa-regular fa-user", display_type: :form_modal, path: ":id/assignee_update",
              modal_configuration: {title: "Select Assignees", confirmation_text: "Submit"} do
              form do
                section "" do
                  alert_box body: "An email notification will be sent to each assignee",
                    type: :info
                  form_field :assignee_ids, input_type: :multi_select, helper_method: :select_options_for_active_employee,
                    label: "Assignees"
                end
              end
              on_submit do
                @ct_support_ticket = ::Catalyst::SupportTicket.find(params[:id])
                @ct_support_ticket.update!(assignee_ids: params.dig(:ct_support_ticket, :assignee_ids))
                @ct_support_ticket
              end
            end
          end
          tab :profile, "" do
            section "Support Ticket Details" do
              field :id
              if bridge_platform
                field :project, field_type: :custom, helper_method: :link_to_project
                field :assignee_names, label: "Assignees"
              end
              field :priority, field_type: :badge, badge_class: PRIORITY_TAG_COLOR
              field :bridge_status, field_type: :badge, badge_class: BRIDGE_STATUS_TAG_COLOR if bridge_platform
              field :platform_status, field_type: :badge, badge_class: PLATFORM_STATUS_TAG_COLOR
              field :attachments, field_type: :attachment
              field :description
            end

            section "Metadata" do
              field :catalyst_version
              field :browser_name
              field :browser_version
              if bridge_platform
                field :platform_ticket_id, field_type: :custom, helper_method: :link_to_platform_ticket,
                  label: "Platform Ticket"
                field :installation_name, field_type: :association, association_name: "catalyst_installation",
                  association_type: "belongs_to"
              end
            end

            section "Log Details" do
              field :created_by_email, label: "Created By Email" if bridge_platform
              field :created_by_name, label: "Created By"
              field :created_at, field_type: :date, format: "%d %b, %Y"
              field :updated_by_name, label: "Updated By"
              field :updated_at, field_type: :date, format: "%d %b, %Y"
            end
          end
          if bridge_platform
            tab :tasks, "tasks", associated_model: "tasks", layout_type: "ct_association_index" do
              column :formatted_id, header: "ID"
              column :title, no_wrap: true
              column :task_type, field_type: :enum
              column :assignee_names, header: "Assignees"
              column :due_date, field_type: :date, format: "%d %b, %Y"
              column :status, field_type: :badge, badge_class: TASK_STATUS_TAG_CLASS
              column :total_time_tracked, header: "Time Tracked"
              column :project_category_name, header: "Project Category", no_wrap: true
              column :company_name, header: "Client"
              column :priority, field_type: :badge, badge_class: TASK_PRIORITY_TAG_CLASS
              column :time_tracked, header: "Time Tracked (without subtasks)"
              column :hourly_rate, header: "Hourly Rate"
              column :invoice_number
              column :invoice_currency_display_name, header: "Invoice Amount Currency"
              column :invoice_amount
              column :invoice_status, field_type: :badge, badge_class: TASK_INVOICE_STATUS_TAG_CLASS
              column :created_by_full_name, header: "Created By"
              column :created_at, field_type: :date, format: "%d %b, %Y"
              column :updated_by_full_name, header: "Updated By"
              column :updated_at, field_type: :date, format: "%d %b, %Y"
            end
          end
        end

        new page_title: "Add Support Ticket", page_description: "Enter all details to add support ticket" do
          section "Details" do
            form_field :name, input_type: :string
            form_field :description, input_type: :rich_text
            form_field :priority, input_type: :single_select, helper_method: :priority_options
            form_field :attachments, input_type: :multi_file_upload
            form_field :catalyst_version, input_type: :hidden, default_value: proc { Catalyst::VERSION }
          end
        end

        edit page_title: "Edit Support Ticket", page_description: "Enter all details to edit support ticket",
          display_if: ->(_) { false } do
          section "Details" do
            form_field :name, input_type: :string
            form_field :description, input_type: :rich_text
            form_field :attachments, input_type: :multi_file_upload
          end
        end

        destroy display_if: ->(_) { false }
      end
    end
  end
end
