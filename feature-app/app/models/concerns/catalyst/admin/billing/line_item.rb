module Catalyst
  module Admin::Billing
    module LineItem
      extend ActiveSupport::Concern

      included do
        catalyst do
          actions only: %i[index show]
          visible_on_sidebar false

          index do
            page_title "Line Items"

            column :invoice_number, header: "Invoice"
            column :description
            column :quantity
          end

          show page_title: :description do
            tab :profile, "" do
              section "Line Item Details" do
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
