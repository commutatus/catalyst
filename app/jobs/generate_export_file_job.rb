class GenerateExportFileJob < ApplicationJob
  queue_as :default

  retry_on StandardError, wait: 30.seconds, attempts: 3

  discard_on StandardError do |job, error|
    file_export = job.arguments.first
    file_export&.failed!
    Airbrake.notify(error) if defined?(Airbrake)
  end

  def perform(file_export)
    Current.user = file_export.exported_by
    CmCurrent.user_permissions = Current.user.cm_role.cm_permissions if Current.user.cm_role.present?
    set_current_for_development

    file_export.attach_export_file
    expires_in = (file_export.expires_at - Time.current).to_i
    model = file_export.cm_model_name
    link = file_export.export_file.url(expires_in:)
    expires_at = file_export.expires_at.utc

    html_body = ::FileExport.email_html_body(model, expires_at)
    subject = "#{model} Export is ready for download"

    SendCmAdminEmailJob.perform_later(
      to: file_export.exported_by.email,
      subject: subject,
      body: html_body,
      button_text: 'Download Excel',
      button_link: link
    )

    file_export.success!
  end

  private

  def set_current_for_development
    return unless Rails.env.development?

    url = Rails.application.credentials[:be_url]
    host = URI.parse(url).host
    protocol = URI.parse(url).scheme
    port = URI.parse(url).port
    ActiveStorage::Current.url_options = { host:, protocol:, port: }
  end
end
