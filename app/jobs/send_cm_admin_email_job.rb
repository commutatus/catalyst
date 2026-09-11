class SendCmAdminEmailJob < ApplicationJob
  retry_on StandardError, attempts: 0

  POSTMARK_ERRORS = {
    Postmark::InactiveRecipientError =>
      "Recipient email address is inactive or has bounced. The recipient needs to be reactivated in Postmark or use a different email address.",
    Postmark::InvalidMessageError =>
      "Invalid email message. Please check that the email has a valid subject and body content.",
    Postmark::Error =>
      ->(e) { "Postmark API error: #{e.message}. Please check your Postmark configuration and try again." }
  }.freeze

  queue_as :default

  def perform(to:, subject:, cc: nil, bcc: nil, reply_to: nil, body: nil, from: nil, from_name: nil,
              template: :standard, partial_file_path: nil, partial_locals: {}, button_text: nil,
              button_link: nil, attachments: [], button_background_color: nil, message_id: nil,
              in_reply_to: nil, references: nil, delivery_method_options: {}, email_template_settings: {},
              logo_url: nil, full_width: false, module_name: nil, record_type: nil, record_id: nil,
              record_url: nil, triggered_by_type: 'system', triggered_by_id: nil,
              notify_on_failure: true)
    @notify_on_failure = notify_on_failure
    to = Array(to).map { |email| email.to_s.strip }
    cc = Array(cc).map { |email| email.to_s.strip } if cc
    bcc = Array(bcc).map { |email| email.to_s.strip } if bcc
    to_recipients = to.map { |email| { 'email' => email, 'status' => 'processing' } }
    cc_recipients = (cc || []).map { |email| { 'email' => email, 'status' => 'processing' } }
    bcc_recipients = (bcc || []).map { |email| { 'email' => email, 'status' => 'processing' } }

    email_job = create_email_log(
      to_recipients: to_recipients,
      cc_recipients: cc_recipients,
      bcc_recipients: bcc_recipients,
      reply_to: reply_to,
      from: from,
      from_name: from_name,
      subject: subject,
      template: template,
      partial_file_path: partial_file_path,
      in_reply_to: in_reply_to,
      references: references,
      delivery_method_options: delivery_method_options,
      attachments: attachments,
      module_name: module_name,
      record_type: record_type,
      record_id: record_id,
      record_url: record_url,
      triggered_by_type: triggered_by_type,
      triggered_by_id: triggered_by_id
    )

    delivered_mail = CmAdminMailer.cm_admin_mail(
      to: Array(to), cc: cc, bcc: bcc, reply_to: reply_to, subject: subject,
      body: body, from: from, from_name: from_name, template: template,
      partial_file_path: partial_file_path, partial_locals: partial_locals,
      button_text: button_text, button_link: button_link, file_attachments: attachments,
      button_background_color: button_background_color, message_id: message_id,
      in_reply_to: in_reply_to, references: references, delivery_method_options: delivery_method_options,
      email_template_settings: email_template_settings, logo_url: logo_url,
      full_width: full_width
    ).deliver_now

    postmark_message_id = delivered_mail.postmark_response&.dig('MessageID')
    inactive_emails = extract_inactive_recipients(delivered_mail.postmark_response)
    email_job&.update!(
      status: :processing,
      sent_at: Time.current,
      message_id: postmark_message_id,
      to: recipients_with_status(to_recipients, 'processed', 'processed_at', Time.current.iso8601, inactive_emails),
      cc: recipients_with_status(cc_recipients, 'processed', 'processed_at', Time.current.iso8601, inactive_emails),
      bcc: recipients_with_status(bcc_recipients, 'processed', 'processed_at', Time.current.iso8601, inactive_emails)
    )
  rescue Postmark::Error => e
    if email_job
      handle_postmark_error(email_job, e, to_recipients, cc_recipients, bcc_recipients)
    else
      Airbrake.notify(e)
    end
  rescue StandardError => e
    if email_job
      handle_email_failure(email_job, e.message, e.class.name, e, to_recipients, cc_recipients, bcc_recipients)
    else
      Airbrake.notify(e)
    end
  end

  private

  def create_email_log(to_recipients:, cc_recipients:, bcc_recipients:, reply_to:, from:, from_name:,
                       subject:, template:, partial_file_path:, in_reply_to:, references:,
                       delivery_method_options:, attachments:, module_name:, record_type:, record_id:,
                       record_url:, triggered_by_type:, triggered_by_id:)
    return nil unless CmAdmin.config.enable_email_logging

    CmEmailLog.create(
      to: to_recipients,
      cc: cc_recipients.presence,
      bcc: bcc_recipients.presence,
      reply_to: reply_to,
      from_email: sender_email(from),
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
  end

  def handle_postmark_error(email_job, error, to_recipients, cc_recipients, bcc_recipients)
    error_class = error.class
    handler = error_class.ancestors.lazy.filter_map { |klass| POSTMARK_ERRORS[klass] }.first
    failure_message = handler.is_a?(Proc) ? handler.call(error) : handler

    handle_email_failure(email_job, failure_message, error_class.name, error, to_recipients, cc_recipients, bcc_recipients)
  end

  def handle_email_failure(email_job, message, error_code, error, to_recipients, cc_recipients, bcc_recipients)
    email_job&.update!(
      status: :failed,
      failure_reason: message&.lines&.first&.strip,
      error_code: error_code,
      raw_error_response: error.backtrace&.first(10)&.join("\n"),
      failed_at: Time.current,
      to: recipients_with_status(to_recipients, 'failed', 'failed_at', Time.current.iso8601),
      cc: recipients_with_status(cc_recipients, 'failed', 'failed_at', Time.current.iso8601),
      bcc: recipients_with_status(bcc_recipients, 'failed', 'failed_at', Time.current.iso8601)
    )
    return unless @notify_on_failure && email_job.present?

    begin
      send_failure_notification(email_job)
    rescue StandardError => e
      Airbrake.notify(e)
    end
  end

  def send_failure_notification(email_job)
    EmailJobNotificationService.new.send_email_job_failure(email_log: email_job)
  end

  def recipients_with_status(recipients, status, timestamp_field = nil, timestamp_value = nil, inactive_emails = nil)
    return recipients unless recipients&.first.is_a?(Hash)

    recipients.map do |recipient|
      if inactive_emails&.include?(recipient['email'].to_s.downcase)
        recipient.merge('status' => 'inactive_recipient', 'processed_at' => timestamp_value, 'failed_at' => Time.current.iso8601)
      else
        recipient.merge('status' => status).tap do |r|
          r[timestamp_field] = timestamp_value if timestamp_field.present?
        end
      end
    end
  end

  def extract_inactive_recipients(postmark_response)
    message = postmark_response&.dig('Message').to_s
    return [] unless message.include?('will not deliver to these inactive addresses:')

    inactive_part = message.split('will not deliver to these inactive addresses:').last
    inactive_part.to_s.scan(/[\w.+-]+@[\w.-]+/).map(&:downcase)
  end

  def sender_email(from)
    raw = from || Rails.configuration.x.project_settings.default_from_email
    return raw if raw.blank?

    raw.match(/<([^>]+)>/)&.[](1) || raw
  end
end
