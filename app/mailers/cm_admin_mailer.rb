class CmAdminMailer < ApplicationMailer
  def cm_admin_mail(to, subject, body, button_text = nil, button_link = nil)
    @body = body
    @button_text = button_text
    @button_link = button_link
    mail(to:, subject:)
  end
end
