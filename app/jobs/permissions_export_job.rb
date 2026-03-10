# frozen_string_literal: true

class PermissionsExportJob < ApplicationJob
  queue_as :default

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
    all_scopes = CmPermission.distinct.pluck(:scope_name).compact.sort.map(&:titleize)

    package = Axlsx::Package.new do |p|
      p.workbook.add_worksheet(name: 'Permissions Export') do |sheet|
        header_style = sheet.styles.add_style(
          bg_color: '4F81BD',
          fg_color: 'FFFFFF',
          sz: 12,
          b: true,
          alignment: { horizontal: :center, vertical: :center }
        )
        sheet.add_row(
          ['Role Name', 'Default Redirect Path', 'Model Name', 'Action Name', 'Scope Name'],
          style: header_style
        )
        roles_to_export.includes(:cm_permissions).each do |role|
          permissions = role.cm_permissions

          if permissions.any?
            permissions.each do |permission|
              sheet.add_row([
                              role.name&.titleize || 'N/A',
                              role.default_redirect_path || 'N/A',
                              permission.ar_model_name&.titleize || 'N/A',
                              permission.action_name&.titleize || 'N/A',
                              permission.scope_name&.titleize || 'N/A'
                            ])
            end
          else
            sheet.add_row([
                            role.name&.titleize || 'N/A',
                            role.default_redirect_path || 'N/A',
                            'N/A',
                            'N/A',
                            'N/A'
                          ])
          end
        end

        sheet.add_data_validation(
          'E2:E1000',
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
