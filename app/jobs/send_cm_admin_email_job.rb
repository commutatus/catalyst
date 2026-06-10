class SendCmAdminEmailJob < ApplicationJob
  queue_as :default

  def perform(to:, subject:, cc: nil, bcc: nil, reply_to: nil, body: nil, from: nil, from_name: nil,
              template: :standard, partial_file_path: nil, partial_locals: {}, button_text: nil,
              button_link: nil, attachments: [], button_background_color: nil, message_id: nil,
              in_reply_to: nil, references: nil, delivery_method_options: {}, email_template_settings: {},
              logo_url: nil, full_width: false, module_name: nil, record_type: nil, record_id: nil,
              record_url: nil, triggered_by_type: 'system', triggered_by_id: nil)
    email_job = CmEmailJob.create!(
      to: Array(to),
      cc: Array(cc).presence,
      bcc: Array(bcc).presence,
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
      to: to, cc: cc, bcc: bcc, reply_to: reply_to, subject: subject,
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
  rescue StandardError => e
    email_job&.update!(
      status: :failed,
      failure_reason: e.message,
      error_code: e.class.name,
      raw_error_response: e.backtrace&.first(10)&.join("\n"),
      failed_at: Time.current
    )
    raise
  end
end
