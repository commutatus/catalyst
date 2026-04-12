# frozen_string_literal: true

module CmAdmin
  module CmPlatformSetting
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions except: %i[new]
        set_display_name 'Platform Setting'
        set_icon 'fa-solid fa-gear'

        cm_index do
          page_title 'Platform Settings'

          filter %i[name], :search, placeholder: 'Search'
          filter :category_id, :multi_select, helper_method: :select_options_for_setting_category,
                                              active_by_default: true

          sortable_columns [{ column: 'updated_at', display_name: 'Updated At', default: true, default_direction: 'desc' }]

          column :name, header: 'Setting'
          column :description
          column :category_name, header: 'Category'
          column :updated_at, field_type: :date
        end

        cm_show page_title: :name do
          tab :profile, '' do
            cm_section 'Setting Details' do
              field :name, label: 'Setting'
              field :slug
              field :description
              field :value
              field :file, field_type: :attachment, display_if: ->(record) { record.file.attached? }
              field :category_name, label: 'Category'
            end
            cm_section 'Log Details' do
              field :created_at, field_type: :date
              field :created_by_name, label: 'Created By'
              field :updated_at, field_type: :date
              field :updated_by_name, label: 'Updated By'
            end
          end
        end

        cm_edit page_title: 'Edit Setting', page_description: 'Enter all details to edit Setting' do
          cm_section 'Setting Details', dynamic_fields: ->(record, _) {
            setting = ::CmPlatformSetting::DEFAULT_SETTINGS.find { |s| s[:name] == record.name }
            form_field :description, input_type: :text
            form_field :value, input_type: (setting.try(:[], :input_type).presence || :text),
                                display_if: ->(record) { setting.try(:[], :input_type) != :single_file_upload },
                                collection: setting.try(:[], :collection)
            form_field :file, input_type: :single_file_upload, display_if: ->(record) { setting.try(:[], :input_type) == :single_file_upload }
          } do
          end
        end
      end
    end
  end
end
