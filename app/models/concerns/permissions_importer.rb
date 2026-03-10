require 'roo'
require 'tempfile'

InvalidRow = Struct.new(:line_number, :identifier, :errors, keyword_init: true)

class PermissionsImporter
  attr_accessor :invalid_rows, :file_content

  def initialize(file_import:)
    @file_content = file_import.import_file.download
    @invalid_rows = []
    @file_import = file_import
    @import_status = nil
    @roles_created_count = 0
    @permissions_created_count = 0
  end

  def run!
    tempfile = nil

    begin
      extension = @file_content[0..3] == "PK\x03\x04" ? :xlsx : :csv
      tempfile = Tempfile.new(['permissions_import', ".#{extension}"])
      tempfile.binmode
      tempfile.write(@file_content)
      tempfile.rewind

      spreadsheet = Roo::Spreadsheet.open(tempfile.path, extension: extension)
      sheet = spreadsheet.sheet(0)

      headers = sheet.row(1).map(&:to_s)

      headers = headers.map do |header|
        normalized = header.downcase.gsub(/\s+/, '_')
        case normalized
        when 'model_name'
          'ar_model_name'
        else
          normalized
        end
      end

      roles_to_create = {}
      role_permissions_map = {}

      (2..sheet.last_row).each_with_index do |row_index, index|
        row_data = [headers, sheet.row(row_index)].transpose.to_h

        row_data = row_data.transform_values { |value| value == 'N/A' ? nil : value&.strip }

        begin
          errors = validate_mandatory_fields(row_data)
          if errors.any?
            @invalid_rows << InvalidRow.new(
              line_number: index + 2,
              identifier: row_data['role_name'] || '',
              errors: { error: errors.join(', ') }
            )
            next
          end

          role = CmRole.find_or_initialize_by(name: row_data['role_name']&.strip)

          if role.new_record?
            role.rank = row_data['rank']&.to_i || 999
            role.default_redirect_path = row_data['default_redirect_path']&.strip

            unless role.valid?
              @invalid_rows << InvalidRow.new(
                line_number: index + 2,
                identifier: row_data['role_name'],
                errors: role.errors.messages
              )
              next
            end

            roles_to_create[role.name] = role
          end

          if row_data['ar_model_name']&.strip.present? && row_data['action_name']&.strip.present?
            role_permissions_map[role.name] ||= []
            role_permissions_map[role.name] << {
              ar_model_name: row_data['ar_model_name']&.strip,
              action_name: row_data['action_name']&.strip,
              scope_name: row_data['scope_name']&.strip || 'all',
              line_number: index + 2,
              identifier: "#{row_data['role_name']} - #{row_data['ar_model_name']}##{row_data['action_name']}"
            }
          end
        rescue StandardError => e
          Sentry.capture_exception(e) if defined?(Sentry)
          @invalid_rows << InvalidRow.new(
            line_number: index + 2,
            identifier: row_data['role_name'] || '',
            errors: { error: e.message }
          )
        end
      end

      if roles_to_create.any? || role_permissions_map.any?
        ActiveRecord::Base.transaction do
          roles_to_create.each_value do |role|
            role.save!
            @roles_created_count += 1
          rescue ActiveRecord::RecordInvalid
            @invalid_rows << InvalidRow.new(
              line_number: 1,
              identifier: role.name,
              errors: role.errors.messages
            )
            raise ActiveRecord::Rollback
          end

          role_permissions_map.each do |role_name, permission_data_list|
            role = CmRole.find_by!(name: role_name)

            permission_data_list.each do |permission_data|
              existing_permission = CmPermission.find_by(
                cm_role_id: role.id,
                ar_model_name: permission_data[:ar_model_name],
                action_name: permission_data[:action_name],
                scope_name: permission_data[:scope_name]
              )

              next if existing_permission

              conflicting_permission = CmPermission.find_by(
                cm_role_id: role.id,
                ar_model_name: permission_data[:ar_model_name],
                action_name: permission_data[:action_name]
              )

              if conflicting_permission
                conflicting_permission.update!(scope_name: permission_data[:scope_name])
                next
              end

              permission = CmPermission.new(
                cm_role_id: role.id,
                ar_model_name: permission_data[:ar_model_name],
                action_name: permission_data[:action_name],
                scope_name: permission_data[:scope_name]
              )

              unless permission.valid?
                @invalid_rows << InvalidRow.new(
                  line_number: permission_data[:line_number],
                  identifier: permission_data[:identifier],
                  errors: permission.errors.messages
                )
                next
              end

              begin
                permission.save!
                @permissions_created_count += 1
              rescue ActiveRecord::RecordInvalid
                @invalid_rows << InvalidRow.new(
                  line_number: permission_data[:line_number],
                  identifier: permission_data[:identifier],
                  errors: permission.errors.messages
                )
              end
            end
          end
        end

        @import_status = if @invalid_rows.empty?
                           :success
                         elsif @roles_created_count.positive? || @permissions_created_count.positive?
                           :partial_success
                         else
                           :failed
                         end

      else
        @import_status = :success
      end
    rescue StandardError => e
      Sentry.capture_exception(e) if defined?(Sentry)
      @import_status = :failed
    ensure
      if tempfile
        tempfile.close
        tempfile.unlink
      end
    end
  end

  def import_status
    @import_status || (@invalid_rows.empty? ? :success : :failed)
  end

  def import_summary
    {
      successful_roles: @roles_created_count,
      successful_permissions: @permissions_created_count,
      failed_rows: @invalid_rows.size,
      status: import_status
    }
  end

  private

  def validate_mandatory_fields(row_data)
    errors = []

    errors << 'Role Name is required' if row_data['role_name']&.strip.blank?

    if row_data['ar_model_name']&.strip.present? || row_data['action_name']&.strip.present?
      errors << 'Model Name is required when Action Name is provided' if row_data['ar_model_name']&.strip.blank?
      errors << 'Action Name is required when Model Name is provided' if row_data['action_name']&.strip.blank?
    end

    errors
  end
end
