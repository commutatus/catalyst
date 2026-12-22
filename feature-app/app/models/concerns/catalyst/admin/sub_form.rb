module Catalyst
  module Admin::SubForm
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: []

        index do
          page_title "Sub Form"

          column :name
          column :position
        end
      end
    end
  end
end
