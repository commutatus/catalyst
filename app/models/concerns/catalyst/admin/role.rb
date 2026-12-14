module Catalyst::Admin::Role
  extend ActiveSupport::Concern

  included do
    catalyst do
      actions only: []
      mcp_actions
      icon_name "fa-solid fa-id-badge"
      display_name "Role"
      additional_permitted_fields [:ct_user_group_ids, {ct_user_group_ids: []}]

      index do
        page_title "Roles & Permissions"

        filter [:name], :search, placeholder: "Search"

        importable class_name: "PermissionsImporter",
          importer_type: "custom_importer",
          sample_file_path: "/permissions_import_sheet.csv",
          display_if: ->(_) { current_action&.name == "index" }

        bulk_action name: "export_permissions",
          display_name: "Export Permissions",
          display_type: :modal,
          success_message: lambda { |_|
            {
              body: "Your Export Permission request is being processed. " \
                    "<a href='#{Catalyst::Engine.mount_path}/ct_file_exports/#{Catalyst::FileExport.last.id}'>View the File Export record for more details.</a>"
            }
          },
          icon_name: "fa-solid fa-file-excel",
          execution_mode: :bulk,
          modal_configuration: {
            title: "Export Permissions",
            description: "Export permissions of all selected roles to an Excel file.",
            confirmation_text: "Export"
          } do |selected_ids|
          @roles = ::Catalyst::Role.where(id: selected_ids)
          file_export = Catalyst::FileExport.create!(
            associated_model_name: "Catalyst::Role",
            exported_by: Current.user,
            action_name: "permissions_export",
            export_type: :custom_export,
            params: {
              user_id: ::Current.user.id,
              role_ids: @roles.pluck(:id)
            }
          )
          PermissionsExportJob.perform_later(file_export, @roles.pluck(:id))
        end

        column :name
        column :is_catalyst_ai_enabled, field_type: :boolean, header: "Catalyst AI"
        column :created_at, field_type: :date, format: "%d %b, %Y"
        column :updated_at, field_type: :date, format: "%d %b, %Y"
      end

      show page_title: :name do
        custom_action name: "create_role_permission", route_type: "member", verb: "post", path: ":id/create_role_permission",
          display_type: :route do
          @role = Catalyst::Role.find(params[:id])
          permission_params = params[:role_permission].except(:submit)
          @role.update_permissions(permission_params)
          @role
        end

        tab :profile, "" do
          section "Role details" do
            field :name
            field :default_redirect_path
            field :is_catalyst_ai_enabled, field_type: :boolean, label: "Catalyst AI"
            field :is_sidekiq_enabled, field_type: :boolean, label: "Sidekiq Dashboard",
              display_if: ->(_) { ::Catalyst::Role.column_names.include?("is_sidekiq_enabled") }
          end
          section "Log Details" do
            field :created_at, field_type: :date, format: "%d %b, %Y"
            field :created_by_full_name, label: "Created By"
            field :updated_at, field_type: :date, format: "%d %b, %Y"
            field :updated_by_full_name, label: "Updated By"
          end
        end
        tab :permissions, "permissions", layout_type: "ct_association_show", partial: "/catalyst/roles/permissions"
      end

      new page_title: "Add Role", page_description: "Enter all details to add role" do
        section "Details" do
          form_field :name, input_type: :string
          form_field :default_redirect_path, input_type: :string,
            helper_text: "Enter a correct path to have default redirect path for this role. Usually it will be #{Catalyst::Engine.mount_path}/<model name in plural>. Example: #{Catalyst::Engine.mount_path}/users"
          form_field :is_catalyst_ai_enabled, input_type: :switch, label: "Catalyst AI",
            helper_text: "Enable the Catalyst AI chat widget for users with this role"
          form_field :is_sidekiq_enabled, input_type: :switch, label: "Sidekiq Dashboard",
            helper_text: "Let users with this role open the Sidekiq dashboard at /sidekiq",
            display_if: ->(_) { ::Catalyst::Role.column_names.include?("is_sidekiq_enabled") }
          form_field :ct_user_group_ids, input_type: :multi_select, helper_method: :select_options_for_ct_user_groups,
            label: "Applicable User Groups", placeholder: "Select User Groups",
            display_if: ->(_) { ::Catalyst::PlatformSetting.user_groups_enabled? },
            helper_text: "Roles with no user group selected stay hidden from group-filtered role dropdowns"
        end
      end

      edit page_title: "Edit Role", page_description: "Enter all details to edit role" do
        section "Details" do
          form_field :name, input_type: :string
          form_field :default_redirect_path, input_type: :string,
            helper_text: "Enter a correct path to have default redirect path for this role. Usually it will be #{Catalyst::Engine.mount_path}/<model name in plural>. Example: #{Catalyst::Engine.mount_path}/users"
          form_field :is_catalyst_ai_enabled, input_type: :switch, label: "Catalyst AI",
            helper_text: "Enable the Catalyst AI chat widget for users with this role"
          form_field :is_sidekiq_enabled, input_type: :switch, label: "Sidekiq Dashboard",
            helper_text: "Let users with this role open the Sidekiq dashboard at /sidekiq",
            display_if: ->(_) { ::Catalyst::Role.column_names.include?("is_sidekiq_enabled") }
          form_field :ct_user_group_ids, input_type: :multi_select, helper_method: :select_options_for_ct_user_groups,
            label: "Applicable User Groups", placeholder: "Select User Groups",
            display_if: ->(_) { ::Catalyst::PlatformSetting.user_groups_enabled? },
            helper_text: "Roles with no group selected stay hidden from group-filtered role dropdowns"
        end
      end
    end
  end
end
