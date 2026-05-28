module CmAdmin
  module ModelName
    extend ActiveSupport::Concern
    STATUS_TAG_CLASS = { active: 'cm-badge-green', disabled: 'cm-badge-red' }.freeze

    included do
      cm_admin do
        actions only: []
        set_icon 'fa fa-database'
        cm_index do
          page_title 'ModelNames'

          filter [:name], :search, placeholder: 'Search'

          custom_action name: 'activate_model_name', route_type: 'member', verb: 'patch', path: ':id/activate_model_name',
                        icon_name: 'fa-regular fa-circle-check', display_type: :button, display_if: lambda(&:disabled?) do
            model_name = ::ModelName.find(params[:id])
            model_name.active!
            model_name
          end

          custom_action name: 'disable_model_name', route_type: 'member', verb: 'patch', path: ':id/disable_model_name',
                        icon_name: 'fa-solid fa-ban', display_type: :button, display_if: lambda(&:active?) do
            model_name = ::ModelName.find(params[:id])
            model_name.disabled!
            model_name
          end

          column :name
          column :status, field_type: :tag, tag_class: STATUS_TAG_CLASS
        end

        cm_show page_title: :name do
          tab :profile, '' do
            cm_section 'ModelName details' do
              field :status, field_type: :tag, tag_class: STATUS_TAG_CLASS
              field :name
            end
            cm_section 'Log Details' do
              field :created_at, field_type: :date, format: '%d %b, %Y'
              field :updated_at, field_type: :date, format: '%d %b, %Y', label: 'Last Updated At'
            end
          end
        end

        cm_new page_title: 'Add ModelName', page_description: 'Enter all details to add ModelName' do
          cm_section 'Details' do
            form_field :name, input_type: :string
          end
        end

        cm_edit page_title: 'Edit ModelName', page_description: 'Enter all details to edit ModelName' do
          cm_section 'Details' do
            form_field :name, input_type: :string
          end
        end
      end
    end
  end
end
