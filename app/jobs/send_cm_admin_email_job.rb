class SendCmAdminEmailJob < ApplicationJob
  queue_as :default

  def perform(to:, subject:, cc: nil, bcc: nil, reply_to: nil, body: nil, from: nil, from_name: nil,
              template: :standard, partial_file_path: nil, partial_locals: {}, button_text: nil,
              button_link: nil, attachments: [], button_background_color: nil, message_id: nil,
              in_reply_to: nil, references: nil, delivery_method_options: {}, email_template_settings: {},
              logo_url: nil, full_width: false)
    CmAdminMailer.cm_admin_mail(
      to: to, cc: cc, bcc: bcc, reply_to: reply_to, subject: subject,
      body: body, from: from, from_name: from_name, template: template,
      partial_file_path: partial_file_path, partial_locals: partial_locals,
      button_text: button_text, button_link: button_link, file_attachments: attachments,
      button_background_color: button_background_color, message_id: message_id,
      in_reply_to: in_reply_to, references: references, delivery_method_options: delivery_method_options,
      email_template_settings: email_template_settings, logo_url: logo_url,
      full_width: full_width
    ).deliver_now
  end
end
