module CmAdmin
  module Holiday
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions only: []
        icon_name "fa-solid fa-calendar-day"

        cm_index do
          page_title "Holidays"
          filter [:name], :search, placeholder: "Search"
          filter :date, :date
          column :name
          column :date, field_type: :date, format: "%d %b, %Y"
        end

        cm_show page_title: :name do
          cm_section "Holiday Details" do
            field :name
            field :date, field_type: :date, format: "%d %b, %Y"
          end
        end

        cm_new page_title: "Add Holiday" do
          cm_section "Holiday Details" do
            form_field :name, input_type: :string
            form_field :date, input_type: :date
          end
        end

        cm_edit page_title: "Edit Holiday" do
          cm_section "Holiday Details" do
            form_field :name, input_type: :string
            form_field :date, input_type: :date
          end
        end
      end
    end
  end
end
