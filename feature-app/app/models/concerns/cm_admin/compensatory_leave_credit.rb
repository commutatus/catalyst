module CmAdmin
  module CompensatoryLeaveCredit
    extend ActiveSupport::Concern

    STATUS_TAG_CLASS = {
      pending: "cm-badge-yellow", approved: "cm-badge-green",
      rejected: "cm-badge-red", lapsed: "cm-badge-gray"
    }.freeze

    included do
      cm_admin do
        actions only: []
        icon_name "fa-solid fa-calendar-plus"
        policy_scopes [
          {scope_name: "all_records", display_name: "All Records"},
          {scope_name: "user_only", display_name: "User Only"}
        ]

        cm_index do
          page_title "Compensatory Leave Credits"
          filter [:reason], :search, placeholder: "Search"
          filter :user_id, :multi_select, helper_method: :select_options_for_user,
            display_name: "User", active_by_default: true
          filter :status, :multi_select, active_by_default: true
          column :user_full_name, header: "User"
          column :earned_on, field_type: :date, format: "%d %b, %Y"
          column :credit_value
          column :status, field_type: :badge, badge_class: STATUS_TAG_CLASS
          column :expires_on, field_type: :date, format: "%d %b, %Y"
          column :created_at, field_type: :date, format: "%d %b, %Y"
        end

        cm_show page_title: :user_full_name do
          custom_action name: "approve", route_type: "member", verb: "patch", path: ":id/approve",
            display_type: :form_modal, icon_name: "fa-regular fa-circle-check",
            modal_configuration: {title: "Approve", confirmation_text: "Approve"},
            display_if: ->(record) { record.pending? } do
            form do
              cm_section "" do
                form_field :approval_comment, input_type: :text
              end
            end
            on_submit do
              credit = ::CompensatoryLeaveCredit.find(params[:id])
              credit.approve(params.dig(:compensatory_leave_credit, :approval_comment))
              credit
            end
          end
          custom_action name: "reject", route_type: "member", verb: "patch", path: ":id/reject",
            display_type: :form_modal, icon_name: "fa-regular fa-ban",
            modal_configuration: {title: "Reject", confirmation_text: "Reject"},
            display_if: ->(record) { record.pending? } do
            form do
              cm_section "" do
                form_field :rejection_comment, input_type: :text
              end
            end
            on_submit do
              credit = ::CompensatoryLeaveCredit.find(params[:id])
              credit.reject(params.dig(:compensatory_leave_credit, :rejection_comment))
              credit
            end
          end

          tab :profile, "" do
            cm_section "Compensatory Leave Credit Details" do
              field :user_full_name, label: "User"
              field :earned_on, field_type: :date, format: "%d %b, %Y"
              field :credit_value
              field :status, field_type: :badge, badge_class: STATUS_TAG_CLASS
              field :expires_on, field_type: :date, format: "%d %b, %Y"
              field :reason
            end
            cm_section "Status Change Log" do
              ::CompensatoryLeaveCredit.statuses.each_key do |status|
                field "#{status}_by_name", label: "#{status.capitalize} By",
                  display_if: ->(record) { record.public_send(:"#{status}_by_name").present? }
                field "#{status}_at", field_type: :date, format: "%d %b, %Y",
                  display_if: ->(record) { record.public_send(:"#{status}_at").present? }
              end
              field :approval_comment, display_if: ->(record) { record.approval_comment.present? }
              field :rejection_comment, display_if: ->(record) { record.rejection_comment.present? }
            end
            cm_section "Log Details" do
              field :created_at, field_type: :date, format: "%d %b, %Y"
              field :updated_at, field_type: :date, format: "%d %b, %Y", label: "Updated At"
            end
          end
        end

        cm_new page_title: "Add Compensatory Leave Credit",
          page_description: "Record compensatory leave earned by working on a holiday or weekend" do
          cm_section "Details" do
            form_field :user_id, input_type: :single_select,
              helper_method: :select_options_for_user,
              display_if: ->(_) { Current.user&.permission_with_scope?(model_name: "CompensatoryLeaveCredit", action_name: "new", scope_name: "all") },
              label: "User", placeholder: "Select User"
            form_field :earned_on, input_type: :date
            form_field :credit_value, input_type: :single_select,
              collection: [["Full Day (1.0)", 1.0], ["Half Day (0.5)", 0.5]]
            form_field :reason, input_type: :text
          end
        end

        cm_edit page_title: "Edit Compensatory Leave Credit" do
          cm_section "Details" do
            form_field :user_id, input_type: :single_select,
              helper_method: :select_options_for_user,
              display_if: ->(_) { Current.user&.permission_with_scope?(model_name: "CompensatoryLeaveCredit", action_name: "edit", scope_name: "all") },
              label: "User", placeholder: "Select User"
            form_field :earned_on, input_type: :date
            form_field :credit_value, input_type: :single_select,
              collection: [["Full Day (1.0)", 1.0], ["Half Day (0.5)", 0.5]]
            form_field :expires_on, input_type: :date,
              display_if: ->(_) { Current.user&.permission_with_scope?(model_name: "CompensatoryLeaveCredit", action_name: "edit", scope_name: "all") }
            form_field :reason, input_type: :text
          end
        end
      end
    end
  end
end
