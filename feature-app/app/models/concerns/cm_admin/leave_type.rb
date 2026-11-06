module CmAdmin
  module LeaveType
    extend ActiveSupport::Concern

    STATUS_TAG_CLASS = {active: "cm-badge-green", disabled: "cm-badge-red"}.freeze

    included do
      cm_admin do
        actions only: []
        icon_name "fa-solid fa-tags"

        cm_index do
          page_title "Leave Types"
          filter [:name], :search, placeholder: "Search"
          filter :status, :single_select
          filter :is_carry_forward, :single_select, collection: [["Yes", true], ["No", false]]

          custom_action name: "activate", route_type: "member", verb: "patch", path: ":id/activate",
            icon_name: "fa-regular fa-circle-check", display_type: :button,
            display_if: ->(record) { record.disabled? } do
            leave_type = ::LeaveType.find(params[:id])
            leave_type.active!
            leave_type
          end
          custom_action name: "disable", route_type: "member", verb: "patch", path: ":id/disable",
            icon_name: "fa-solid fa-ban", display_type: :button,
            display_if: ->(record) { record.active? } do
            leave_type = ::LeaveType.find(params[:id])
            leave_type.disabled!
            leave_type
          end
          custom_action name: "apply_before_data", route_type: "member", verb: "get",
            path: ":id/apply_before_data", display_type: :route do
            leave_type = ::LeaveType.find(params[:id])
            {apply_before_days: leave_type.apply_before_days, name: leave_type.name}
          end

          column :name
          column :status, field_type: :badge, badge_class: STATUS_TAG_CLASS
          column :annual_quota, header: "Annual Allocation (Auto)"
          column :apply_before_days
          column :is_carry_forward, field_type: :boolean
          column :is_compensatory, field_type: :boolean
        end

        cm_show page_title: :name do
          tab :profile, "" do
            cm_section "Leave Type details" do
              field :name
              field :status, field_type: :badge, badge_class: STATUS_TAG_CLASS
              field :annual_quota, label: "Annual Allocation (Auto)", display_if: ->(record) { !record.is_compensatory? }
              field :is_carry_forward, field_type: :boolean
              field :maximum_carry_forward_quota, display_if: ->(record) { record.is_carry_forward? }
              field :is_compensatory, field_type: :boolean
              field :expiry_days, label: "Expiry (Days)", display_if: ->(record) { record.is_compensatory? }
              field :apply_before_days
              field :description, field_type: :rich_text
            end
            cm_section "Log Details" do
              field :created_at, field_type: :date, format: "%d %b, %Y"
              field :updated_at, field_type: :date, format: "%d %b, %Y", label: "Updated At"
            end
          end
        end

        cm_new page_title: "Add Leave Type", page_description: "Enter all details to add Leave Type" do
          cm_section "Details" do
            form_field :name, input_type: :string
            form_field :annual_quota, input_type: :integer
            form_field :is_carry_forward, input_type: :switch,
              html_attrs: {"data-action": "change->fields#show",
                           "data-cm-visible-id": "maximum_carry_forward_quota"}
            form_field :maximum_carry_forward_quota, input_type: :integer,
              html_attrs: {data: {fields_target: "cmVisible", cm_required: true}}
            form_field :is_compensatory, input_type: :switch
            form_field :expiry_days, input_type: :integer
            form_field :apply_before_days, input_type: :integer
            form_field :description, input_type: :rich_text
          end
        end

        cm_edit page_title: "Edit Leave Type", page_description: "Enter all details to edit Leave Type" do
          cm_section "Details" do
            form_field :name, input_type: :string
            form_field :annual_quota, input_type: :integer
            form_field :is_carry_forward, input_type: :switch,
              html_attrs: {"data-action": "change->fields#show",
                           "data-cm-visible-id": "maximum_carry_forward_quota"}
            form_field :maximum_carry_forward_quota, input_type: :integer,
              html_attrs: {data: {fields_target: "cmVisible", cm_required: true}}
            form_field :is_compensatory, input_type: :switch, disabled: ->(_) { true }
            form_field :expiry_days, input_type: :integer,
              display_if: ->(record) { record.is_compensatory? }
            form_field :apply_before_days, input_type: :integer
            form_field :description, input_type: :rich_text
          end
        end
      end
    end
  end
end
