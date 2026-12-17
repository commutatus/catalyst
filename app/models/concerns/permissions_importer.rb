require "roo"
require "tempfile"

InvalidRow = Struct.new(:line_number, :identifier, :errors)

class PermissionsImporter
  attr_accessor :invalid_rows, :file_content

  def initialize(file_import:)
    @file_content = file_import.import_file.download
    @invalid_rows = []
    @file_import = file_import
    @import_status = nil
    @roles_created_count = 0
    @permissions_created_count = 0
    @permissions_updated_count = 0
    @permissions_unchanged_count = 0
  end

  def run!
    tempfile = nil

    begin
      extension = (@file_content[0..3] == "PK\x03\x04") ? :xlsx : :csv
      tempfile = Tempfile.new(["permissions_import", ".#{extension}"])
      tempfile.binmode
      tempfile.write(@file_content)
      tempfile.rewind

      Catalyst::ImportLimits.check_uncompressed_size!(tempfile.path) if extension == :xlsx
      spreadsheet = Roo::Spreadsheet.open(tempfile.path, extension:)
      sheet = spreadsheet.sheet(0)
      check_row_count!(sheet, extension)

      headers = sheet.row(1).map(&:to_s)

      headers = headers.map do |header|
        normalized = header.downcase.gsub(/\s+/, "_")
        case normalized
        when "model_name"
          "ar_model_name"
        else
          normalized
        end
      end

      roles_to_create = {}
      role_permissions_map = {}

      (2..sheet.last_row).each_with_index do |row_index, index|
        row_values = sheet.row(row_index)
        row_data = headers.each_with_index.to_h { |header, i| [header, row_values[i]] }

        row_data = row_data.transform_values { |value| (value == "N/A") ? nil : value&.to_s&.strip }

        begin
          if (error = permission_error(row_data))
            @invalid_rows << InvalidRow.new(
              line_number: index + 2,
              identifier: permission_identifier(row_data),
              errors: {permission: [error]}
            )
            next
          end

          role = Catalyst::Role.find_or_initialize_by(name: row_data["role_name"]&.strip)

          if role.new_record?
            role.default_redirect_path = row_data["default_redirect_path"]&.strip

            unless role.valid?
              @invalid_rows << InvalidRow.new(
                line_number: index + 2,
                identifier: row_data["role_name"],
                errors: role.errors.messages
              )
              next
            end

            roles_to_create[role.name] = role
          end

          if row_data["ar_model_name"]&.strip.present? && row_data["action_name"]&.strip.present?
            scope_name = row_data["scope_name"]&.strip
            # Skip rows with "No Access" scope — means the permission should not be granted
            next if scope_name.blank? || scope_name == Catalyst::NO_ACCESS

            role_permissions_map[role.name] ||= []
            role_permissions_map[role.name] << {
              ar_model_name: row_data["ar_model_name"]&.strip,
              action_name: row_data["action_name"]&.strip,
              scope_name: scope_name,
              line_number: index + 2,
              identifier: permission_identifier(row_data)
            }
          end
        rescue => e
          Catalyst.report_error(e, line_number: index + 2, identifier: row_data["role_name"] || "")
          @invalid_rows << InvalidRow.new(
            line_number: index + 2,
            identifier: row_data["role_name"] || "",
            errors: {error: e.message}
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
            role = Catalyst::Role.find_by!(name: role_name)

            permission_data_list.each do |permission_data|
              existing_permission = Catalyst::Permission.find_by(
                ct_role_id: role.id,
                ar_model_name: permission_data[:ar_model_name],
                action_name: permission_data[:action_name],
                scope_name: permission_data[:scope_name]
              )

              if existing_permission
                @permissions_unchanged_count += 1
                next
              end

              conflicting_permission = Catalyst::Permission.find_by(
                ct_role_id: role.id,
                ar_model_name: permission_data[:ar_model_name],
                action_name: permission_data[:action_name]
              )

              if conflicting_permission
                conflicting_permission.update!(scope_name: permission_data[:scope_name])
                @permissions_updated_count += 1
                next
              end

              permission = Catalyst::Permission.new(
                ct_role_id: role.id,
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
        elsif [@roles_created_count, @permissions_created_count, @permissions_updated_count, @permissions_unchanged_count].any?(&:positive?)
          :partial_success
        else
          :failed
        end

      else
        @import_status = @invalid_rows.empty? ? :success : :failed
      end
    rescue Catalyst::ImportLimits::ExceededError => e
      @invalid_rows << InvalidRow.new(line_number: 1, identifier: "limit_exceeded", errors: e.message)
      @import_status = :failed
    rescue => e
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

  # Streams XLSX rows first, because last_row loads the whole sheet into memory.
  def check_row_count!(sheet, extension)
    return Catalyst::ImportLimits.check_row_count!(sheet.last_row.to_i - 1) unless extension == :xlsx

    sheet.each_row_streaming.with_index { |_row, index| Catalyst::ImportLimits.check_row_count!(index) }
  end

  def permission_identifier(row_data)
    "#{row_data["role_name"]} - #{row_data["ar_model_name"]}##{row_data["action_name"]}"
  end

  def permission_error(row_data)
    model_name, action_name, scope_name = row_data.values_at("ar_model_name", "action_name", "scope_name").map(&:presence)
    return if model_name.nil? || action_name.nil? || scope_name.nil? || scope_name == Catalyst::NO_ACCESS

    permission = Catalyst::Permission.new(ar_model_name: model_name, action_name:, scope_name:)
    model = Catalyst::Model.find_by(name: permission.ar_model_name)
    return "#{model_name} is not a model with role permissions" if model.nil? || model.override_policy
    return "#{action_name} is not an action of #{model_name}" if permission.declared_scopes.nil?

    "#{scope_name} is not a scope of #{model_name}##{action_name}" unless permission.declared_scope?
  end
end
