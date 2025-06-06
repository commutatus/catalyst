module CmAdmin::Translation
  extend ActiveSupport::Concern
  included do
    cm_admin do
      actions only: %i[]
      set_icon 'fa fa-file-upload'
      cm_index do
        page_title 'File Import'
        page_description 'Manage all file import progress here'

        filter %i[id key], :search, placeholder: 'ID, Key'
        filter :locale, :single_select,
               helper_method: :available_locales,
               placeholder: 'Locale'

        column :id
        column :locale
        column :key
        column :value
      end

      cm_show page_title: :id do
        tab :profile, '' do
          cm_show_section 'Import details' do
            field :id, label: 'Import ID'
            field :locale
            field :key
            field :value
          end
        end
      end

      cm_new page_title: 'Add Locale', page_description: 'Enter all detail to add locale' do
        cm_section 'Details' do
          form_field :locale, input_type: :single_select, helper_method: :available_locales,
                              placeholder: 'Select Locale'
          form_field :key, input_type: :string, placeholder: 'Table column header or label name'
          form_field :value, input_type: :string, placeholder: 'Enter Value'
        end
      end

      cm_edit page_title: 'Edit Locale', page_description: 'Enter all detail to edit locale' do
        cm_section 'Details' do
          form_field :locale, input_type: :single_select, helper_method: :available_locales,
                              placeholder: 'Select Locale'
          form_field :key, input_type: :string, placeholder: 'Table column header or label name'
          form_field :value, input_type: :string, placeholder: 'Enter Value'
        end
      end
    end
  end
end
