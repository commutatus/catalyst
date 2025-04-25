class CmAdminMailer < ApplicationMailer
  def cm_admin_mail(to, subject, body, partial_file_path, partial_locals, button_text, button_link, file_attachments)
    @body = body
    @partial_file_path = partial_file_path
    @partial_locals = partial_locals
    @button_text = button_text
    @button_link = button_link

    file_attachments.each do |attachment|
      attachment = attachment.with_indifferent_access
      attachments[attachment[:filename]] = attachment[:file_content]
    end

    mail(to:, subject:)
  end
end
