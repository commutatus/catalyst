require 'open-uri'

class CmAdminMailer < ApplicationMailer
  include EnvironmentHelper

  def cm_admin_mail(to:, subject:, body:, from:, from_name:, template:, partial_file_path:, partial_locals:,
                    button_text:, button_link:, file_attachments:, cc: nil, bcc: nil, reply_to: nil, button_background_color: nil,
                    message_id: nil, in_reply_to: nil, references: nil, delivery_method_options: {})
    @from_email = from
    @from_name = from_name
    @body = body
    @partial_file_path = partial_file_path
    @partial_locals = partial_locals
    @template = template
    @button_text = button_text
    @button_link = button_link
    @button_background_color = button_background_color.presence || '#0D6EFD'

    file_attachments.each do |attachment|
      attachment = attachment.with_indifferent_access
      attachments[attachment[:filename]] = if attachment.key?(:url_path)
                                             URI.open(attachment[:url_path]).read
                                           else
                                             Base64.decode64(attachment[:file_content])
                                           end
    end

    options = { to:, subject: }
    options[:from] = "#{env_prefix}#{@from_name}<#{@from_email}>" if @from_email.present?
    options[:cc] = cc if cc.present?
    options[:bcc] = bcc if bcc.present?
    options[:reply_to] = reply_to if reply_to.present?
    options[:delivery_method_options] = delivery_method_options if delivery_method_options.present?
    options[:message_id] = message_id if message_id.present?
    options[:in_reply_to] = in_reply_to if in_reply_to.present?
    options[:references] = references if references.present?

    mail(options)
  end
end
