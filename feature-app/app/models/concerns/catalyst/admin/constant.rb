module Catalyst
  module Admin::Constant
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: []
        icon_name "fa fa-database"
        sort column: "created_at", display_name: "Created At", default: true, default_direction: "desc"
        sort column: "position", display_name: "Position"

        index do
          page_title "Constant"

          filter %i[name short_code], :search, placeholder: "Search"
          filter :constant_type, :single_select, helper_method: :all_constant_types_option, placeholder: "Constant Type"
          filter :created_at, :date, placeholder: "Created at"
          filter :updated_at, :date, placeholder: "Updated at"

          column :name
          column :constant_type, header: "Constant Type"
          column :parent_name
          column :short_code
        end

        show page_title: :name do
          tab :profile, "" do
            section "Constant details" do
              field :name
              field :constant_type, label: "Constant Type"
              field :parent_name
              field :short_code
              field :position
            end
          end
        end

        new page_title: "Add Constant", page_description: "Enter all details to add Constant" do
          section "Details" do
            form_field :name, input_type: :string
            form_field :constant_type, input_type: :single_select, helper_method: :all_constant_types_option,
              placeholder: "Select constant type"
            form_field :parent_id, input_type: :single_select, helper_method: :select_options_for_constant_parent,
              placeholder: "Select Parent"
            form_field :short_code, input_type: :string
          end
        end

        edit page_title: "Edit Constant", page_description: "Enter all details to edit Constant" do
          section "Details" do
            form_field :name, input_type: :string
            form_field :constant_type, input_type: :single_select, helper_method: :all_constant_types_option,
              placeholder: "Select constant type"
            form_field :parent_id, input_type: :single_select, helper_method: :select_options_for_constant_parent,
              placeholder: "Select Parent"
            form_field :short_code, input_type: :string
            form_field :position, input_type: :integer
          end
        end
      end
    end
  end
end
