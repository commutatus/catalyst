module CmAdmin
  module Billing
    module LineItem
      extend ActiveSupport::Concern

      included do
        cm_admin do
          actions only: %i[index show]
          visible_on_sidebar false

          cm_index do
            page_title "Line Items"

            column :invoice_number, header: "Invoice"
            column :description
            column :quantity
          end

          cm_show page_title: :description do
            tab :profile, "" do
              cm_section "Line item details" do
                field :invoice_number, label: "Invoice"
                field :description
                field :quantity
              end
            end
          end
        end
      end
    end
  end
end
