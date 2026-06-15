class FileImportProcessorJob < ApplicationJob
  queue_as :default

  SUPPORTED_FORMATS = %w[.csv .xlsx].freeze
  ENCODING_ERROR_MESSAGE = 'This CSV file is not encoded as UTF-8. The system supports UTF-8 CSV files and XLSX files only. ' \
                           'Please save the file as UTF-8 CSV or upload an XLSX version and try again.'
  UNSUPPORTED_FORMAT_ERROR_MESSAGE = 'Unsupported file format. Supported formats are UTF-8 CSV and XLSX.'

  def perform(file_import)
    valid, error_message = validate_file(file_import)
    unless valid
      file_import.update(status: :failed, completed_at: DateTime.now,
                         validation_error: error_message)
      send_import_completion_email(file_import)
      return
    end

    model = CmAdmin::Model.find_by({ name: file_import.associated_model_name })
    file_import.update(status: :in_progress)
    importer = model.importer.class_name.classify.constantize.new(file_import: file_import)
    case model.importer.importer_type.to_s
    when 'csv_importer'
      run_csv_importer(importer, file_import)
    when 'custom_importer'
      run_custom_importer(importer, file_import)
    end
    send_import_completion_email(file_import)
  end

  # All logic are from csv_importer gem
  def run_csv_importer(importer, file_import)
    if importer.valid_header?
      importer.run!
      if importer.report.success?
        file_import.update(status: :success, completed_at: DateTime.now)
      else
        identifier = importer.config.identifiers.first
        invalid_items_array = importer.report.invalid_rows.map { |row| [row.line_number, row.model.send(identifier), row.errors] }
        file_import.update(status: :failed, completed_at: DateTime.now, invalid_row_items: invalid_items_array)
      end
    else
      file_import.update(status: :failed, completed_at: DateTime.now,
                         invalid_row_items: [[1, 'invalid_header', { invalid_header: importer.report.message }]])
    end
  end

  def run_custom_importer(importer, file_import)
    importer.run!
    invalid_items_array = importer.invalid_rows.map { |row| [row.line_number, row.identifier, row.errors] }
    status = if importer.respond_to?(:import_status)
               importer.import_status
             else
               importer.invalid_rows.empty? ? :success : :failed
             end

    file_import.update(status: status, completed_at: DateTime.now, invalid_row_items: invalid_items_array)
  end

  def validate_file(file_import)
    return [false, 'No file attached.'] unless file_import.import_file.attached?

    filename = file_import.imported_file_name.to_s.downcase
    extension = File.extname(filename)

    unless SUPPORTED_FORMATS.include?(extension)
      return [false, UNSUPPORTED_FORMAT_ERROR_MESSAGE]
    end

    return validate_csv_encoding(file_import) if extension == '.csv'

    [true, nil]
  end

  def validate_csv_encoding(file_import)
    content = file_import.import_file.download
    content = content.dup.force_encoding('UTF-8')

    return [false, ENCODING_ERROR_MESSAGE] if invalid_encoding?(content)

    [true, nil]
  rescue Encoding::InvalidByteSequenceError, Encoding::UndefinedConversionError
    [false, ENCODING_ERROR_MESSAGE]
  rescue ArgumentError
    [false, ENCODING_ERROR_MESSAGE]
  end

  def invalid_encoding?(content)
    return true if content.start_with?("\xFF\xFE", "\xFE\xFF") # UTF-16 BOM
    return true if content.start_with?("\x00\x00\xFE\xFF", "\xFF\xFE\x00\x00") # UTF-32 BOM
    return true if content.include?("\x00") # Null bytes
    return true unless content.valid_encoding?

    !valid_csv_content?(content)
  end

  def valid_csv_content?(content)
    CSV.parse(content.lines.first(10).join, headers: true, encoding: 'UTF-8')
    true
  rescue CSV::MalformedCSVError => e
    !encoding_related_error?(e.message)
  end

  def encoding_related_error?(message)
    message.include?('encoding') || message.include?('byte') || message.include?('invalid')
  end

  private

  def send_import_completion_email(file_import)
    return unless file_import.added_by.respond_to?(:email)

    CmAdmin.send_email(
      to: file_import.added_by.email,
      subject: file_import.import_email_subject,
      partial_file_path: file_import.import_email_partial_path,
      partial_locals: { file_import: },
      button_text: 'View File Import',
      button_link: file_import.import_link
    )
  end
end
