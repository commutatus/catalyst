module CmAdmin
  module Constant
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions only: []
        set_icon 'fa fa-database'
        mcp_actions
        sortable_columns [{ column: 'created_at', display_name: 'Created At', default: true, default_direction: 'desc' },
                          { column: 'position', display_name: 'Position' }]

        cm_index do
          page_title 'Constant'

          filter %i[name short_code], :search, placeholder: 'Search'
          filter :constant_type, :single_select, helper_method: :all_constant_types_option, placeholder: 'Constant Type'
          filter :created_at, :date, placeholder: 'Created at'
          filter :updated_at, :date, placeholder: 'Updated at'

          column :name
          column :constant_type, header: 'Constant Type'
          column :parent_name
          column :short_code
        end

        cm_show page_title: :name do
          tab :profile, '' do
            cm_section 'Constant details' do
              field :name
              field :constant_type, label: 'Constant Type'
              field :parent_name
              field :short_code
              field :position
            end
          end
        end

        cm_new page_title: 'Add Constant', page_description: 'Enter all details to add Constant' do
          cm_section 'Details' do
            form_field :name, input_type: :string
            form_field :constant_type, input_type: :single_select, helper_method: :all_constant_types_option,
                                       placeholder: 'Select constant type'
            form_field :parent_id, input_type: :single_select, helper_method: :select_options_for_constant_parent,
                                   placeholder: 'Select Parent'
            form_field :short_code, input_type: :string
          end
        end

        cm_edit page_title: 'Edit Constant', page_description: 'Enter all details to edit Constant' do
          cm_section 'Details' do
            form_field :name, input_type: :string
            form_field :constant_type, input_type: :single_select, helper_method: :all_constant_types_option,
                                       placeholder: 'Select constant type'
            form_field :parent_id, input_type: :single_select, helper_method: :select_options_for_constant_parent,
                                   placeholder: 'Select Parent'
            form_field :short_code, input_type: :string
            form_field :position, input_type: :integer
          end
        end
      end
    end
  end
end
