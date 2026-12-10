module Catalyst
  module Admin::SubForm
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: %i[index new show create edit update destroy]
        mcp_actions only: %i[list get aggregate create update]
        icon_name "fa-regular fa-file-lines"
        description "Sub forms nested under demo forms, each with an attachment and an ordered position."

        index do
          page_title "Sub Forms"

          filter %i[name], :search, placeholder: "Search"
          filter :demo_form_id, :single_select, helper_method: :select_options_for_demo_form, placeholder: "Demo Form"

          column :name
          column :demo_form_name, header: "Demo Form"
          column :position
          column :created_at, field_type: :datetime, format: "%d %b, %Y %H:%M", header: "Created At"
        end

        show page_title: :name do
          tab :profile, "" do
            section "Sub Form details" do
              field :name
              field :demo_form_name, label: "Demo Form"
              field :position, field_type: :integer
              field :attachment, field_type: :image
              field :created_at, field_type: :datetime, format: "%d %b, %Y %H:%M", label: "Created At"
            end
          end
        end

        new page_title: "Add Sub Form", page_description: "Enter all details to add Sub Form" do
          section "Details" do
            form_field :name, input_type: :string, placeholder: "Enter name", is_required: true
            form_field :demo_form_id, input_type: :single_select, helper_method: :select_options_for_demo_form,
              placeholder: "Select demo form", is_required: true
            form_field :attachment, input_type: :single_file_upload, image_preview: true
          end
        end

        edit page_title: "Edit Sub Form", page_description: "Enter all details to edit Sub Form" do
          section "Details" do
            form_field :name, input_type: :string, placeholder: "Enter name", is_required: true
            form_field :demo_form_id, input_type: :single_select, helper_method: :select_options_for_demo_form,
              placeholder: "Select demo form", is_required: true
            form_field :attachment, input_type: :single_file_upload, image_preview: true
          end
        end
      end
    end
  end
end
