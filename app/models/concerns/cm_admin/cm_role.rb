module CmAdmin::CmRole
  extend ActiveSupport::Concern
  included do
    cm_admin do
      actions only: []
      set_icon 'fa fa-database'
      cm_index do
        page_title 'Roles & Permissions'
        set_display_name 'Role'

        filter [:name], :search, placeholder: 'Search'

        column :name
        column :created_at, field_type: :date, format: '%d %b, %Y'
        column :updated_at, field_type: :date, format: '%d %b, %Y'
      end

      cm_show page_title: :name do

        custom_action name: 'create_role_permission', route_type: 'member', verb: 'post', path: ':id/create_role_permission',
                      display_type: :route do
          @role = CmRole.find(params[:id])

          updates = []
          params[:role_permission].except(:submit).each do |model_name, action_arr|
            action_names = action_arr.select { |k, v| k if v.key?('is_checked') }.keys
            action_names << 'create' if action_names.include?('new')
            action_names << 'update' if action_names.include?('edit')

            # bulk delete all unchecked permissions.
            # The callbacks don't get triggered, but that's ok since we explicitly add the appropriate hidden permissions.
            @role.cm_permissions.where(ar_model_name: model_name).where.not(action_name: action_names).delete_all

            action_arr.each do |action_name, selected_option|
              if selected_option.has_key?('is_checked')
                updates << {
                  action_name: action_name,
                  ar_model_name: model_name,
                  cm_role_id: @role.id,
                  scope_name: selected_option['scope_name']
                }

                # explicitly add hidden permissions
                if action_name == 'new'
                  updates << {
                    action_name: 'create',
                    ar_model_name: model_name,
                    cm_role_id: @role.id,
                    scope_name: selected_option['scope_name']
                  }
                elsif action_name == 'edit'
                  updates << {
                    action_name: 'update',
                    ar_model_name: model_name,
                    cm_role_id: @role.id,
                    scope_name: selected_option['scope_name']
                  }
                end

              end
            end

          end

          # bulk update permissions, postgres needs a unique index to use upsert_all
          CmPermission.upsert_all(updates, unique_by: :index_cm_permissions_on_model_action_role, record_timestamps: true)

          @role
        end

        tab :profile, '' do
          cm_show_section 'Role details' do
            field :name
            field :default_redirect_path
            field :created_at, field_type: :date, format: '%d %b, %Y'
            field :updated_at, field_type: :date, format: '%d %b, %Y'
          end
        end

        tab :permissions, 'permissions', layout_type: 'cm_association_show', partial: '/cm_admin/roles/permissions'
      end

      cm_new page_title: 'Add Role', page_description: 'Enter all details to add role' do
        cm_section 'Details' do
          form_field :name, input_type: :string
          form_field :default_redirect_path, input_type: :string, helper_text: 'Enter a correct path to have default redirect path for this role. Usually it will be /cm_admin/<model name in plural>. Example: /cm_admin/users'
        end
      end

      cm_edit page_title: 'Edit Role', page_description: 'Enter all details to edit role' do
        cm_section 'Details' do
          form_field :name, input_type: :string
          form_field :default_redirect_path, input_type: :string, helper_text: 'Enter a correct path to have default redirect path for this role. Usually it will be /cm_admin/<model name in plural>. Example: /cm_admin/users'
        end
      end
    end
  end
end
