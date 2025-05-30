class CmAdminMailer < ApplicationMailer
  def cm_admin_mail(from, from_name, to, subject, template, body, partial_file_path, partial_locals, button_text, button_link, file_attachments)
    @from_email = from
    @from_name = from_name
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

    options = { to:, subject: }
    options[:from] = "#{environment_prefix}#{@from_name}<#{@from_email}>" if @from_email.present?

    mail(options)
  end

  def environment_prefix
    case Rails.env
    when 'development'
      '[DEV] '
    when 'staging'
      '[STG] '
    when 'production'
      ''
    else
      "[#{Rails.env}]"
    end
  end
end
