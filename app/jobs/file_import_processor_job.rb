class FileImportProcessorJob < ApplicationJob
  queue_as :default

  def perform(file_import)
    file_import.update(status: :in_progress)
    importer_class_name = file_import.importer_class_name
    importer_type = file_import.import_type
    if importer_class_name.blank? || importer_type.blank?
      model = CmAdmin::Model.find_by({ name: file_import.associated_model_name })
      importer_class_name = model.importer.class_name
    end
    importer = importer_class_name.classify.constantize.new(file_import: file_import)
    run_importer(importer, file_import)
    send_import_completion_email(file_import)
  rescue StandardError => e
    Airbrake.notify(e)
    file_import.update(status: :failed, completed_at: DateTime.now,
                       invalid_row_items: [{ line_number: 1, identifier: 'Unknown', errors: [e.message] }])
  end

  def run_importer(importer, file_import)
    importer.run!
    invalid_items_array = importer.invalid_rows.map { |row| [row.line_number, row.identifier, row.errors] }
    status = if importer.respond_to?(:import_status)
               importer.import_status
             else
               importer.invalid_rows.empty? ? :success : :failed
             end

    file_import.update(status: status, completed_at: DateTime.now, invalid_row_items: invalid_items_array)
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
