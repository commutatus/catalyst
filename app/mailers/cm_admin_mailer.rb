class CmAdminMailer < ApplicationMailer
  def cm_admin_mail(to, subject, body, partial_file_path, partial_locals, button_text, button_link)
    @body = body
    @partial_file_path = partial_file_path
    @partial_locals = partial_locals
    @button_text = button_text
    @button_link = button_link
    mail(to:, subject:)
  end
end
