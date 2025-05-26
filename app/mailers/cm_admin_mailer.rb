class CmAdminMailer < ApplicationMailer
  def cm_admin_mail(from, to, subject, template, body, partial_file_path, partial_locals, button_text, button_link, file_attachments)
    @body = body
    @partial_file_path = partial_file_path
    @partial_locals = partial_locals
    @template = template
    @button_text = button_text
    @button_link = button_link

    file_attachments.each do |attachment|
      attachment = attachment.with_indifferent_access
      attachments[attachment[:filename]] = if attachment.key?(:url_path)
                                             URI.open(attachment[:url_path]).read
                                           else
                                             Base64.decode64(attachment[:file_content])
                                           end
    end

    options = { to: to, subject: subject }
    options[:from] = from if from.present?

    mail(options)
  end
end
