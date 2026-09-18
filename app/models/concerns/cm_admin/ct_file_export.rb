module CmAdmin
  module CtFileExport
    extend ActiveSupport::Concern
    STATUS_TAG_COLOR = { queued: 'cm-badge-blue', in_progress: 'cm-badge-yellow', success: 'cm-badge-green', failed: 'cm-badge-red',
                         partial_success: 'cm-badge-orange' }.freeze

    included do
      cm_admin do
        actions only: %i[index show history]
        icon_name 'fa fa-file-export'
        display_name 'File Export'
        policy_scopes [{ display_name: 'User Only', scope_name: :only_current_user }]
        sort column: 'created_at', display_name: 'Exported At', default: true, default_direction: 'desc'

        cm_index do
          page_description 'Manage all File Exports here'

          filter %i[id associated_model_name action_name], :search, placeholder: 'ID, Table Name'

          filter :associated_model_name, :single_select,
                 collection: ::CmAdmin.config.cm_admin_models.map { |model| [model.name.titleize, model.name] },
                 placeholder: 'Table Name', display_name: 'Table Name'
          filter :created_at, :date, placeholder: 'Exported At', display_name: 'Exported At'

          column :id
          column :display_name, header: 'Model Name', field_type: :enum
          column :associated_model_id, header: 'Record ID', field_type: :custom, helper_method: :link_to_associated_model
          column :action_name, header: 'Action', field_type: :enum
          column :url, field_type: :link, link_text: 'Link <i class="fa fa-arrow-up-right-from-square"></i>', header: 'Export URL'
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
          column :export_file_url, field_type: :link, link_text: 'Download <i class="fa fa-download"></i>', header: 'Exported File'
          column :created_at, header: 'Exported At', field_type: :datetime, format: '%B %d, %Y, %H:%M %p'
          column :exported_by_name, header: 'Exported By'
        end

        cm_show page_title: :id do
          tab :profile, '' do
            cm_section 'Export Details' do
              field :id, label: 'ID'
              field :display_name, label: 'Model name'
              field :table_name, label: 'Table Name'
              field :associated_model_id, label: 'Record ID', field_type: :custom, helper_method: :link_to_associated_model
              field :action_name, label: 'Action', field_type: :enum
              field :url, field_type: :link, link_text: 'Link <i class="fa fa-arrow-up-right-from-square"></i>', label: 'Export URL'
              field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
              field :export_file_url, field_type: :link, link_text: 'Download <i class="fa fa-download"></i>', label: 'Exported File'
              field :exported_by_name, label: 'Exported By'
            end
            cm_section 'Log Details' do
              field :created_at, label: 'Exported At', field_type: :datetime, format: '%B %d, %Y, %H:%M %p'
              field :completed_at, label: 'Completed At', field_type: :datetime, format: '%B %d, %Y, %H:%M %p'
              field :error_message, display_if: ->(record) { record.error_message.present? }
            end
          end
        end
      end
    end
  end
end
