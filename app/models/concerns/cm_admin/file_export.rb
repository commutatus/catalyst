module CmAdmin
  module FileExport
    extend ActiveSupport::Concern
    STATUS_TAG_COLOR = { queued: 'active-one', in_progress: 'active-two', success: 'completed', failed: 'danger' }.freeze
    included do
      cm_admin do
        actions only: %i[index show history]
        set_icon 'fa fa-file-export'
        sortable_columns [
          { column: 'created_at', display_name: 'Exported At', default: true, default_direction: 'desc' }
        ]
        cm_index do
          page_title 'File Exports'
          page_description 'Manage all File Exports here'
          set_policy_scopes [
            { display_name: 'Only Mine', scope_name: :only_current_user }
          ]

          filter %i[id associated_model_name action_name], :search, placeholder: 'ID, Table Name'

          filter :associated_model_name, :single_select,
                 collection: ::CmAdmin.config.cm_admin_models.map { |model| [model.name.titleize, model.name] },
                 placeholder: 'Table Name', display_name: 'Table Name'
          filter :status, :single_select,
                 collection: [['Queued', 'queued'], ['In Progress', 'in_progress'], ['Success', 'success'], ['Failed', 'failed']],
                 placeholder: 'Status'
          filter :created_at, :date, placeholder: 'Exported At', display_name: 'Exported At'
          filter :exported_by_id, :single_select,
                 collection: ::User.all.map { |user| [user.full_name, user.id] },
                 placeholder: 'Exported By', display_name: 'Exported By'

          column :id
          column :associated_model_name, header: 'Table Name', field_type: :enum
          column :associated_model_id, header: 'Record ID', field_type: :custom, helper_method: :link_to_associated_model
          column :action_name, header: 'Action', field_type: :enum
          column :status, field_type: :tag, tag_class: STATUS_TAG_COLOR
          column :export_file_link, header: 'Exported File'
          column :created_at, header: 'Exported At', field_type: :datetime, format: '%B %d, %Y, %H:%M %p'
          column :exported_by_name, header: 'Exported By'
        end

        cm_show page_title: :id do
          tab :profile, '' do
            cm_show_section 'Export Details' do
              field :id, label: 'ID'
              field :associated_model_name, label: 'Table Name', field_type: :enum
              field :associated_model_id, label: 'Record ID', field_type: :custom, helper_method: :link_to_associated_model
              field :action_name, label: 'Action', field_type: :enum
              field :url, field_type: :custom, helper_method: :link_to_exported_url, label: 'Export URL'
              field :status, field_type: :tag, tag_class: STATUS_TAG_COLOR
              field :export_file_link, label: 'Exported File'
              field :exported_by_name, label: 'Exported By'
            end

            cm_show_section 'Log Details' do
              field :created_at, label: 'Exported At', field_type: :datetime, format: '%B %d, %Y, %H:%M %p'
              field :completed_at, label: 'Completed At', field_type: :datetime, format: '%B %d, %Y, %H:%M %p'
            end
          end
        end
      end
    end
  end
end
