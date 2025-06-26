class SendCmAdminEmailJob < ApplicationJob
  queue_as :default

  def perform(to:, subject:, body: nil, from: nil, from_name: nil, template: :standard, partial_file_path: nil, partial_locals: {}, button_text: nil, button_link: nil, attachments: [])
    CmAdminMailer.cm_admin_mail(from, from_name, to, subject, template, body, partial_file_path, partial_locals, button_text, button_link, attachments).deliver_now
  end
end
