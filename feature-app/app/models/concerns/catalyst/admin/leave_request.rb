module Catalyst
  module Admin::LeaveRequest
    extend ActiveSupport::Concern

    STATUS_TAG_CLASS = {
      pending: "ct-badge-yellow", approved: "ct-badge-green", rejected: "ct-badge-red",
      cancelled: "ct-badge-gray", availed: "ct-badge-blue", expired: "ct-badge-gray"
    }.freeze

    included do
      catalyst do
        actions only: []
        icon_name "fa-solid fa-paper-plane"
        policy_scopes [
          {scope_name: "user_only", display_name: "User Only"},
          {scope_name: "approved_or_availed", display_name: "Approved/Availed Only"}
        ]
        sort column: "start_date", display_name: "Start Date", default_direction: "asc", default: true

        index view_type: :calendar do
          page_title "Leave Requests"
          filter [:reason], :search, placeholder: "Search"
          filter :user_id, :multi_select, helper_method: :select_options_for_user,
            display_name: "Leave Applicant", active_by_default: true
          filter :status, :multi_select, active_by_default: true
          filter :leave_type_id, :multi_select, helper_method: :select_options_for_leave_type,
            display_name: "Leave Type", active_by_default: true
          filter :start_date, :date
          filter :end_date, :date
          filter :currently_on_leave, :single_select, helper_method: :ct_boolean_filter_options,
            filter_with: :currently_on_leave

          calendar_view date_field: :start_date, end_field: :end_date, color_by: :status

          custom_action name: "cancel", route_type: "member", verb: "patch", path: ":id/cancel",
            icon_name: "fa-solid fa-xmark", display_type: :modal,
            modal_configuration: {title: "Cancel Leave Request",
                                  description: "Are you sure you want to cancel the leave request?", confirmation_text: "Yes"},
            display_if: ->(record) { record.can_cancel? } do
            request = ::LeaveRequest.find(params[:id])
            request.cancel
            request
          end

          column :user_full_name, header: "Leave Applicant", card_title: true
          column :leave_type_name, header: "Leave Type"
          column :duration_type, field_type: :enum, header: "Duration Type"
          column :start_date, field_type: :date, format: "%d %b %Y"
          column :end_date, field_type: :date, format: "%d %b %Y"
          column :status, field_type: :badge, badge_class: STATUS_TAG_CLASS
          column :duration
          column :created_at, field_type: :date, format: "%d %b %Y", header: "Created At"
        end

        show page_title: :user_full_name do
          use_block Catalyst::Admin::Blocks::Approval::ACTIONS, reject_if: ->(record) { record.pending? || record.approved? }

          tab :profile, "" do
            section "Leave Request details" do
              field :leave_type_name, label: "Leave Type"
              field :duration_type, field_type: :enum
              field :day_session, field_type: :enum, display_if: ->(record) { record.half_day? }, label: "Session"
              field :status, field_type: :badge, badge_class: STATUS_TAG_CLASS
              field :start_date, field_type: :date, format: "%d %b, %Y"
              field :end_date, field_type: :date, format: "%d %b, %Y"
              field :duration
              field :reason
              field :user_full_name, label: "Leave Applicant"
            end
            use_block Catalyst::Admin::Blocks::StatusChangeLog::SECTION
          end
        end

        new page_title: "Add Leave Request", page_description: "Enter all details to add Leave Request" do
          section "Details" do
            form_field :user_id, input_type: :single_select,
              helper_method: :select_options_for_user,
              display_if: lambda { |_|
                ::Current.user&.permission_with_scope?(model_name: "LeaveRequest", action_name: "new", scope_name: "all")
              },
              label: "Leave Applicant", placeholder: "Select leave applicant"
            form_field :leave_type_id, input_type: :single_select, helper_method: :select_options_for_active_leave_type
            form_field :duration_type, input_type: :single_select,
              html_attrs: {"data-action": "change->fields#show",
                           "data-ct-visible-id": "end_date day_session",
                           "data-ct-toggle-values": '{ "end_date": "multiple_days", "day_session": "half_day" }'}
            form_field :start_date, input_type: :date
            form_field :end_date, input_type: :date,
              html_attrs: {"data-fields-target": "ctVisible", "data-ct-required": "true"}
            form_field :day_session, input_type: :single_select,
              html_attrs: {"data-fields-target": "ctVisible", "data-ct-required": "true"}
            form_field :reason, input_type: :text
          end
        end

        edit page_title: "Edit Leave Request", page_description: "Enter all details to edit Leave Request" do
          section "Details" do
            form_field :user_id, input_type: :single_select,
              helper_method: :select_options_for_user,
              display_if: lambda { |_|
                ::Current.user&.permission_with_scope?(model_name: "LeaveRequest", action_name: "edit", scope_name: "all")
              },
              label: "Leave Applicant", placeholder: "Select leave applicant"
            form_field :leave_type_id, input_type: :single_select,
              helper_method: :select_options_for_active_leave_type,
              display_if: lambda { |_|
                ::Current.user&.permission_with_scope?(model_name: "LeaveRequest", action_name: "edit", scope_name: "all")
              }
            form_field :duration_type, input_type: :single_select,
              display_if: lambda { |_|
                ::Current.user&.permission_with_scope?(model_name: "LeaveRequest", action_name: "edit", scope_name: "all")
              },
              html_attrs: {"data-action": "change->fields#show",
                           "data-ct-visible-id": "end_date day_session",
                           "data-ct-toggle-values": '{ "end_date": "multiple_days", "day_session": "half_day" }'}
            form_field :start_date, input_type: :date,
              display_if: lambda { |_|
                ::Current.user&.permission_with_scope?(model_name: "LeaveRequest", action_name: "edit", scope_name: "all")
              }
            form_field :end_date, input_type: :date,
              display_if: lambda { |_|
                ::Current.user&.permission_with_scope?(model_name: "LeaveRequest", action_name: "edit", scope_name: "all")
              },
              html_attrs: {"data-fields-target": "ctVisible", "data-ct-required": "true"}
            form_field :day_session, input_type: :single_select,
              display_if: lambda { |_|
                ::Current.user&.permission_with_scope?(model_name: "LeaveRequest", action_name: "edit", scope_name: "all")
              },
              html_attrs: {"data-fields-target": "ctVisible", "data-ct-required": "true"}
            form_field :reason, input_type: :text
          end
        end
      end
    end
  end
end
