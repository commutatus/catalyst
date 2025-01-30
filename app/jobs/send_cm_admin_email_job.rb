class SendCmAdminEmailJob < ApplicationJob
  queue_as :default

  def perform(to, subject, body, button_text = nil, button_link = nil)
    CmAdminMailer.cm_admin_mail(to, subject, body, button_text, button_link).deliver_now
  end
end
