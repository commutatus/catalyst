module CmAdmin
  module Billing
    module Invoice
      extend ActiveSupport::Concern

      STATUS_TAG_COLOR = {draft: "cm-badge-gray", sent: "cm-badge-blue", paid: "cm-badge-green"}.freeze

      included do
        cm_admin do
          actions except: %i[import]
          icon_name "fa-solid fa-file-invoice"
          description "Invoices, a namespaced model (Billing::Invoice) used to test namespaced model support."
          mcp_actions only: %i[list get aggregate create update]

          cm_index do
            page_title "Invoices"
            filter %i[number customer_name], :search, placeholder: "Search"

            custom_action name: "mark_paid", display_name: "Mark as Paid", path: ":id/mark_paid",
              icon_name: "fa fa-check", route_type: "member", verb: :patch, display_type: :button,
              display_if: ->(invoice) { !invoice.paid? } do
              invoice = ::Billing::Invoice.find(params[:id])
              invoice.paid!
              invoice
            end

            column :number
            column :customer_name
            column :amount
            column :issued_on, field_type: :date, format: "%d %b, %Y"
            column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
          end

          cm_show page_title: :number do
            tab :profile, "" do
              cm_section "Invoice details" do
                field :number
                field :customer_name
                field :amount
                field :issued_on, field_type: :date, format: "%d %b, %Y"
                field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
              end
            end

            tab :line_items, "line_items", associated_model: :line_items, layout_type: "cm_association_index",
              associated_model_name: "Billing::LineItem" do
              column :description
              column :quantity
            end
          end

          cm_new page_title: "Add Invoice" do
            cm_section "Details" do
              form_field :number, input_type: :string, is_required: true
              form_field :customer_name, input_type: :string
              form_field :amount, input_type: :decimal
              form_field :issued_on, input_type: :date
            end
          end

          cm_edit page_title: "Edit Invoice" do
            cm_section "Details" do
              form_field :number, input_type: :string, is_required: true
              form_field :customer_name, input_type: :string
              form_field :amount, input_type: :decimal
              form_field :issued_on, input_type: :date
            end
          end
        end
      end
    end
  end
end
