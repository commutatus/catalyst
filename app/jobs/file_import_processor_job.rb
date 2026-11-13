class FileImportProcessorJob < ApplicationJob
  queue_as :default

  NOTIFICATION_TYPES = {"success" => :success, "partial_success" => :warning, "failed" => :danger}.freeze

  def perform(file_import)
    file_import.update(status: :in_progress)
    importer_class_name = file_import.importer_class_name
    importer_type = file_import.import_type
    if importer_class_name.blank? || importer_type.blank?
      model = CmAdmin::Model.find_by({name: file_import.associated_model_name})
      importer_class_name = model.importer.class_name
    end
    importer = importer_class_name.classify.constantize.new(file_import: file_import)
    run_importer(importer, file_import)
    send_import_completion_email(file_import)
    notify_importer(file_import)
  rescue => e
    CmAdmin.report_error(e)
    file_import.update(status: :failed, completed_at: DateTime.now,
      invalid_row_items: [[1, "Unknown", [e.message]]])
    notify_importer(file_import)
  end

  def run_importer(importer, file_import)
    importer.run!
    invalid_items_array = importer.invalid_rows.map { |row| [row.line_number, row.identifier, row.errors] }
    status =
      if importer.respond_to?(:import_status)
        importer.import_status
      else
        importer.invalid_rows.empty? ? :success : :failed
      end

    file_import.update(status: status, completed_at: DateTime.now, invalid_row_items: invalid_items_array)
  end

  private

  def notify_importer(file_import)
    return unless CmAdmin::Notifier.available?

    CmAdmin.notify(
      file_import.added_by,
      title: file_import.import_email_subject,
      type: NOTIFICATION_TYPES.fetch(file_import.status.to_s, :info),
      link: CmAdmin::Engine.routes.url_helpers.cm_show_ct_file_import_path(file_import.id),
      link_text: "View import",
      realtime: true
    )
  rescue => e
    CmAdmin.report_error(e)
  end

  def send_import_completion_email(file_import)
    return unless file_import.added_by.respond_to?(:email)

    CmAdmin.send_email(
      to: file_import.added_by.email,
      subject: file_import.import_email_subject,
      partial_file_path: file_import.import_email_partial_path,
      partial_locals: {file_import:},
      button_text: "View File Import",
      button_link: file_import.import_link
    )
  end
end
