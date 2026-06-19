class SendCmAdminEmailJob < ApplicationJob
  queue_as :default

  def perform(to:, subject:, cc: nil, bcc: nil, reply_to: nil, body: nil, from: nil, from_name: nil,
              template: :standard, partial_file_path: nil, partial_locals: {}, button_text: nil,
              button_link: nil, attachments: [], button_background_color: nil, message_id: nil,
              in_reply_to: nil, references: nil, delivery_method_options: {}, email_template_settings: {},
              logo_url: nil, full_width: false, module_name: nil, record_type: nil, record_id: nil,
              record_url: nil, triggered_by_type: 'system', triggered_by_id: nil)
    to_recipients = Array(to).map { |email| { 'email' => email, 'status' => 'processing' } }
    cc_recipients = Array(cc).map { |email| { 'email' => email, 'status' => 'processing' } }
    bcc_recipients = Array(bcc).map { |email| { 'email' => email, 'status' => 'processing' } }

    email_job = CmEmailLog.create(
      to: to_recipients,
      cc: cc_recipients.presence,
      bcc: bcc_recipients.presence,
      reply_to: reply_to,
      from_email: from,
      from_name: from_name,
      subject: subject,
      template_name: template&.to_s,
      partial_file_path: partial_file_path,
      in_reply_to: in_reply_to,
      references: references,
      delivery_method_options: delivery_method_options.presence,
      attachment_metadata: attachments.map { |a| { filename: a[:filename] } }.presence,
      module_name: module_name,
      record_type: record_type,
      record_id: record_id,
      record_url: record_url,
      triggered_by_type: triggered_by_type,
      triggered_by_id: triggered_by_id,
      status: :processing
    )

    delivered_mail = CmAdminMailer.cm_admin_mail(
      to: Array(to), cc: cc, bcc: bcc, reply_to: reply_to, subject: subject,
      body: body, from: from, from_name: from_name, template: template,
      partial_file_path: partial_file_path, partial_locals: partial_locals,
      button_text: button_text, button_link: button_link, file_attachments: attachments,
      button_background_color: button_background_color,
      in_reply_to: in_reply_to, references: references, delivery_method_options: delivery_method_options,
      email_template_settings: email_template_settings, logo_url: logo_url,
      full_width: full_width
    ).deliver_now


    postmark_message_id = delivered_mail.postmark_response&.dig('MessageID')
    email_job.update!(status: :success, sent_at: Time.current, message_id: postmark_message_id)
    email_job.update(to: to_recipients.map { |r| r.merge('status' => 'success') })
    email_job.update(cc: cc_recipients.map { |r| r.merge('status' => 'success') }) if cc_recipients.present?
    email_job.update(bcc: bcc_recipients.map { |r| r.merge('status' => 'success') }) if bcc_recipients.present?
  rescue Postmark::InactiveRecipientError => e
    failure_message = "Recipient email address is inactive or has bounced. The recipient needs to be reactivated in Postmark or use a different email address."
    handle_email_failure(email_job, failure_message, e.class.name, e, to_recipients, cc_recipients, bcc_recipients)
    raise Postmark::InactiveRecipientError, failure_message
  rescue Postmark::InvalidMessageError => e
    failure_message = "Invalid email message. Please check that the email has a valid subject and body content."
    handle_email_failure(email_job, failure_message, e.class.name, e, to_recipients, cc_recipients, bcc_recipients)
    raise Postmark::InvalidMessageError, failure_message
  rescue Postmark::ApiError => e
    failure_message = "Postmark API error: #{e.message}. Please check your Postmark configuration and try again."
    handle_email_failure(email_job, failure_message, e.class.name, e, to_recipients, cc_recipients, bcc_recipients)
    raise Postmark::ApiError, failure_message
  rescue StandardError => e
    handle_email_failure(email_job, e.message, e.class.name, e, to_recipients, cc_recipients, bcc_recipients)
    raise
  end

  private

  def handle_email_failure(email_job, message, error_code, error, to_recipients, cc_recipients, bcc_recipients)
    email_job&.update!(
      status: :failed,
      failure_reason: message,
      error_code: error_code,
      raw_error_response: error.backtrace&.first(10)&.join("\n"),
      failed_at: Time.current
    )
    return unless to_recipients.first.is_a?(Hash)

    email_job&.update(to: to_recipients.map { |r| r.merge('status' => 'failed') })
    email_job&.update(cc: cc_recipients.map { |r| r.merge('status' => 'failed') }) if cc_recipients.present?
    email_job&.update(bcc: bcc_recipients.map { |r| r.merge('status' => 'failed') }) if bcc_recipients.present?
  end
end
