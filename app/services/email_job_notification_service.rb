# frozen_string_literal: true

class EmailJobNotificationService
  def send_email_job_failure(email_log:)
    recipients = notification_recipients
    return if recipients.blank?

    send_failure_notification(email_log, recipients)
  rescue => e
    Rails.error.report(e, handled: true, source: "cm_admin", context: {message: "Failed to send email job failure notification"})
  end

  private

  def notification_recipients
    CmPermission
      .where(ar_model_name: "CmEmailLog", action_name: "receive_email_notifications")
      .joins(cm_role: :users)
      .pluck("users.email")
      .uniq
      .compact
  end

  def send_failure_notification(email_log, recipients)
    email_log_url = build_email_log_url(email_log)
    module_name = email_log.module_name.presence || "Unknown Module"

    CmAdmin.send_email(
      to: recipients,
      subject: "#{EnvironmentHelper.env_prefix}⚠️ Email Delivery Failure Detected for #{module_name}",
      partial_file_path: "layouts/email_templates/email_job_alerts/failure_alert",
      partial_locals: {
        email_log_id: email_log.id,
        message_id: email_log.message_id_display,
        module_name: module_name,
        subject: email_log.subject,
        from_email: email_log.from_email,
        recipients: email_log.to,
        failure_reason: email_log.failure_reason,
        email_log_url: email_log_url
      },
      button_text: "View Email Job",
      button_link: email_log_url,
      notify_on_failure: false
    )
  rescue => e
    Rails.error.report(e, handled: true, source: "cm_admin", context: {message: "Failed to send email job failure notification email"})
  end

  def build_email_log_url(email_log)
    base_url = Rails.application.credentials[:be_url].presence
    return unless base_url

    "#{base_url}/cm_admin/cm_email_logs/#{email_log.id}"
  end
end
