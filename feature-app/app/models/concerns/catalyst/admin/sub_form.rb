module Catalyst
  module Admin::SubForm
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: []
        icon_name "fa fa-database"
        sort column: "position", display_name: "Position"
        sort column: "created_at", display_name: "Created At"

        index do
          page_title "Sub Form"

          column :name
        end
      end
    end
  end
end
