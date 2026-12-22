class GenerateExportFileJob < ApplicationJob
  queue_as :default

  def perform(file_export)
    file_export.in_progress!
    Current.user = file_export.exported_by
    Catalyst::Authorization.load_permissions
    set_current_for_development

    file_export.attach_export_file

    if file_export.processing_errors&.any?
      file_export.mark_partial_success
    else
      file_export.success!
    end

    send_export_email(file_export)
  rescue Catalyst::Utils::FilterParamsTooLargeError => e
    # Not raised again: it fails the same way on every retry.
    file_export&.mark_failed(e.message)
  rescue => e
    file_export&.mark_failed(e.message)
    raise e
  end

  private

  def send_export_email(file_export)
    expires_in = (file_export.expires_at - Time.now).to_i
    model = file_export.associated_model_name&.pluralize
    link = file_export.export_file.url(expires_in:)
    expires_at = file_export.expires_at.utc
    html_body = ::Catalyst::FileExport.email_html_body(model, expires_at)
    subject = "#{model} Export is ready for download"

    Catalyst::SendEmailJob.perform_later(to: file_export.exported_by.email, subject: subject, body: html_body,
      button_text: "Download Excel", button_link: link)
  end

  def set_current_for_development
    return unless Rails.env.development?

    url = Rails.application.credentials[:be_url]
    host = URI.parse(url).host
    protocol = URI.parse(url).scheme
    port = URI.parse(url).port
    ActiveStorage::Current.url_options = {host:, protocol:, port:}
  end
end
