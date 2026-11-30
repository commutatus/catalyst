module Catalyst
  module Admin::Holiday
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: []
        icon_name "fa-solid fa-calendar-day"

        index do
          page_title "Holidays"
          filter [:name], :search, placeholder: "Search"
          filter :date, :date
          column :name
          column :date, field_type: :date, format: "%d %b, %Y"
        end

        show page_title: :name do
          section "Holiday Details" do
            field :name
            field :date, field_type: :date, format: "%d %b, %Y"
          end
        end

        new page_title: "Add Holiday" do
          section "Holiday Details" do
            form_field :name, input_type: :string
            form_field :date, input_type: :date
          end
        end

        edit page_title: "Edit Holiday" do
          section "Holiday Details" do
            form_field :name, input_type: :string
            form_field :date, input_type: :date
          end
        end
      end
    end
  end
end
