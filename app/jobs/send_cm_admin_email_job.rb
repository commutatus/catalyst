class SendCmAdminEmailJob < ApplicationJob
  queue_as :default

  def perform(from:, to:, subject:, template:, body:, partial_file_path:, partial_locals:, button_text:, button_link:, attachments:)
    CmAdminMailer.cm_admin_mail(from, to, subject, template, body, partial_file_path, partial_locals, button_text, button_link,
                                attachments).deliver_now
  end
end
