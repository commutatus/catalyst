module Catalyst
  module Admin::BlogCategory
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: []
        icon_name "fa-solid fa-tags"

        index do
          page_title "Blog Categories"
          filter %i[name], :search, placeholder: "Search"

          column :id
          column :name
          column :color_name
        end

        show page_title: :name do
          tab :profile, "" do
            section "Blog Category details" do
              field :id, label: "ID"
              field :name
              field :color_name
              field :slug
            end
            row do
              show_section "Log Details" do
                field :created_at, label: "Created At", field_type: :date, format: "%d %b, %Y"
                field :updated_at, label: "Updated At", field_type: :date, format: "%d %b, %Y"
              end
            end
          end
        end

        new page_title: "Add Blog Category", page_description: "Enter all details to add Blog Category" do
          section "Details" do
            form_field :name
            form_field :color_id, input_type: :single_select, helper_method: :select_options_for_color
          end
        end

        edit page_title: "Edit Blog Category", page_description: "Enter all details to edit Blog Category" do
          section "Details" do
            form_field :name
            form_field :color_id, input_type: :single_select, helper_method: :select_options_for_color
            form_field :slug
          end
        end
      end
    end
  end
end
