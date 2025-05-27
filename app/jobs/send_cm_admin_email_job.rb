class SendCmAdminEmailJob < ApplicationJob
  queue_as :default

  def perform(to:, subject:, body:, from: nil, template: :standard, partial_file_path: nil, partial_locals: {}, button_text: nil, button_link: nil, attachments: [])
    CmAdminMailer.cm_admin_mail(to, subject, body, from, template, partial_file_path, partial_locals, button_text, button_link, attachments).deliver_now
  end
end
