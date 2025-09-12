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
          permission_params = params[:role_permission].except(:submit)
          @role.update_permissions(permission_params)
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
          form_field :default_redirect_path, input_type: :string,
                                             helper_text: 'Enter a correct path to have default redirect path for this role. Usually it will be /cm_admin/<model name in plural>. Example: /cm_admin/users'
        end
      end

      cm_edit page_title: 'Edit Role', page_description: 'Enter all details to edit role' do
        cm_section 'Details' do
          form_field :name, input_type: :string
          form_field :default_redirect_path, input_type: :string,
                                             helper_text: 'Enter a correct path to have default redirect path for this role. Usually it will be /cm_admin/<model name in plural>. Example: /cm_admin/users'
        end
      end
    end
  end
end
