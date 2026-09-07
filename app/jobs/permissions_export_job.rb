# frozen_string_literal: true

class PermissionsExportJob < ApplicationJob
  queue_as :default

  UNUSED_ACTIONS = %w[custom_action_modal custom_action create update].freeze

  def perform(file_export, role_ids)
    xlsx_content = generate_xlsx_content(role_ids)
    xlsx_filename = "permissions_export_#{Date.current.strftime('%Y%m%d')}.xlsx"

    file_export.export_file.attach(
      io: StringIO.new(xlsx_content),
      filename: xlsx_filename,
      content_type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
    )

    file_export.update!(status: :success)
  rescue StandardError => e
    if defined?(file_export) && file_export
      file_export.mark_failed(e.message)
    end

    raise e
  end

  private

  def generate_xlsx_content(role_ids)
    roles_to_export = CmRole.where(id: role_ids).order(:name)
    cm_models = CmAdmin.config.cm_admin_models.sort_by(&:display_name)
                       .reject { |model| model.override_policy == true }
    all_scopes = (cm_models.flat_map(&:policy_scopes).pluck(:scope_name).compact.map(&:to_s).uniq.sort + [CmAdmin::NO_ACCESS]).uniq

    package = Axlsx::Package.new do |p|
      p.workbook.add_worksheet(name: 'Permissions Export') do |sheet|
        header_style = sheet.styles.add_style(
          bg_color: 'D3D3D3',
          fg_color: '000000',
          sz: 12,
          b: true,
          alignment: { horizontal: :center, vertical: :center }
        )
        sheet.add_row(
          ['Role Name', 'Default Redirect Path', 'Model Name', 'Action Name', 'Scope Name'],
          style: header_style
        )

        roles_to_export.includes(:cm_permissions).each do |role|
          saved_permissions = role.cm_permissions.group_by(&:ar_model_name)

          cm_models.each do |model|
            model_saved = saved_permissions[model.name] || []
            available_actions = model.available_actions.reject do |action|
              UNUSED_ACTIONS.include?(action.name) || !action.display_on_permission_page?
            end

            if available_actions.empty?
              sheet.add_row([
                              role.name || 'N/A',
                              role.default_redirect_path || 'N/A',
                              model.name,
                              'N/A',
                              'N/A'
                            ])
              next
            end

            available_actions.each do |action|
              permission = model_saved.find { |perm| perm.action_name == action.name }
              sheet.add_row([
                              role.name || 'N/A',
                              role.default_redirect_path || 'N/A',
                              model.name,
                              action.name,
                              permission&.scope_name || CmAdmin::NO_ACCESS
                            ])
            end

            next unless model.name == 'CmEmailLog'

            notify_permission = model_saved.find { |perm| perm.action_name == 'receive_email_notifications' }
            sheet.add_row([
                            role.name || 'N/A',
                            role.default_redirect_path || 'N/A',
                            model.name,
                            'receive_email_notifications',
                            notify_permission&.scope_name || CmAdmin::NO_ACCESS
                          ])
          end
        end

        sheet.add_data_validation(
          'E2:E10000',
          type: :list,
          formula1: %("#{all_scopes.join(',')}"),
          showDropDown: false,
          showErrorMessage: true,
          errorTitle: 'Invalid Scope',
          error: 'Please select a valid scope from the dropdown',
          errorStyle: :stop
        )

        # Set column widths
        sheet.column_widths 20, 25, 20, 15, 20

        # Freeze header row
        sheet.sheet_view.pane do |pane|
          pane.top_left_cell = 'A2'
          pane.state = :frozen_split
          pane.y_split = 1
        end
      end
    end

    package.to_stream.read
  end
end
