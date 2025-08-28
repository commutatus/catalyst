class SendCmAdminEmailJob < ApplicationJob
  queue_as :default

  def perform(to:, cc: nil, bcc: nil, reply_to: nil, subject:, body: nil, from: nil, from_name: nil, template: :standard, partial_file_path: nil, partial_locals: {}, button_text: nil, button_link: nil, attachments: [])
    CmAdminMailer.cm_admin_mail(
      to: to, cc: cc, bcc: bcc, reply_to: reply_to, subject: subject,
      body: body, from: from, from_name: from_name, template: template,
      partial_file_path: partial_file_path, partial_locals: partial_locals,
      button_text: button_text, button_link: button_link, file_attachments: attachments
    ).deliver_now
  end
end
