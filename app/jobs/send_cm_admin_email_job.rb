class SendCmAdminEmailJob < ApplicationJob
  queue_as :default

  def perform(to, subject, body, partial_file_path, partial_locals, button_text, button_link)
    CmAdminMailer.cm_admin_mail(to, subject, body, partial_file_path, partial_locals, button_text, button_link).deliver_now
  end
end
