module CmAdmin
  module CtFileImport
    extend ActiveSupport::Concern
    STATUS_TAG_COLOR = { in_progress: 'cm-badge-yellow', success: 'cm-badge-green', failed: 'cm-badge-red',
                         partial_success: 'cm-badge-orange' }.freeze

    included do
      cm_admin do
        actions only: %i[index show history]
        icon_name 'fa fa-file-upload'
        display_name 'File Import'
        policy_scopes [
          { display_name: 'User Only', scope_name: :only_current_user }
        ]
        cm_index do
          page_description 'Manage all file import progress here'

          filter %i[id associated_model_name], :search, placeholder: 'ID, Table Name'
          filter :status, :single_select,
                 collection: %w[in_progress success failed partial_success],
                 placeholder: 'Status'
          filter :created_at, :date, placeholder: 'Created At'

          column :id
          column :imported_file_name, header: 'File'
          column :created_at, header: 'Created At', field_type: :datetime, format: '%B %d, %Y, %H:%M %p'
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
          column :display_name, header: 'Model name'
          column :action_name, header: 'Action'
          column :import_type, field_type: :enum
          column :importer_class_name, header: 'Importer'
          column :added_by_name, header: 'Uploaded By'
        end

        cm_show page_title: :display_title do
          tab :profile, '' do
            cm_section 'Import Details' do
              field :id, label: 'Import ID'
              field :import_file, label: 'File', field_type: :attachment
              field :created_at, label: 'Created At', field_type: :datetime, format: '%B %d, %Y, %H:%M %p'
              field :completed_at, label: 'Completed At', field_type: :datetime, format: '%B %d, %Y, %H:%M %p'
              field :display_name, label: 'Model name'
              field :associated_model_name, label: 'Table Name'
              field :associated_model_id, label: 'Table Record ID'
              field :action_name, label: 'Action'
              field :importer_class_name, label: 'Importer Class'
              field :import_type, field_type: :enum
              field :added_by_name, label: 'Uploaded By'
              field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
            end
            cm_section 'Errors', display_if: ->(record) { record.invalid_row_items.present? } do
              field :invalid_row_items, field_type: :custom, helper_method: :formatted_error_message
            end
          end
        end
      end
    end
  end
end
