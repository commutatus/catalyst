class SendCmAdminEmailJob < ApplicationJob
  queue_as :default

  def perform(from: nil, to:, subject:, template: :standard, body:, partial_file_path: nil, partial_locals: {}, button_text: nil, button_link: nil, attachments: [])
    CmAdminMailer.cm_admin_mail(from, to, subject, template, body, partial_file_path, partial_locals, button_text, button_link, attachments).deliver_now
  end
end
