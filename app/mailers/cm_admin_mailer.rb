require 'open-uri'

class CmAdminMailer < ApplicationMailer
  include EnvironmentHelper
  helper CmAdmin::ApplicationHelper

  def cm_admin_mail(to:, subject:, body:, file_attachments:, from: nil, from_name: nil, template: nil, partial_file_path: nil,
                    partial_locals: nil, button_text: nil, button_link: nil, cc: nil,
                    bcc: nil, reply_to: nil, button_background_color: nil, message_id: nil, in_reply_to: nil,
                    references: nil, delivery_method_options: {}, logo_url: nil, email_template_settings: {},
                    full_width: false)
    @from_email = from
    @from_name = from_name
    @body = body
    @partial_file_path = partial_file_path
    @partial_locals = partial_locals
    @template = template
    @button_text = button_text
    @button_link = button_link
    @button_background_color = button_background_color.presence || '#0D6EFD'
    @logo_url = logo_url.presence || Rails.configuration.x.project_settings.logo_url
    @show_copyright = if email_template_settings[:show_copyright].nil?
                        CmAdmin.config.email_template_settings[:show_copyright]
                      else
                        email_template_settings[:show_copyright]
                      end
    @footer_content = email_template_settings[:footer_content].presence ||
                      CmAdmin.config.email_template_settings[:footer_content]
    @full_width = full_width

    # rubocop:disable Security/Open
    file_attachments.each do |attachment|
      attachment = attachment.with_indifferent_access
      attachments[attachment[:filename]] = if attachment.key?(:url_path)
                                             URI.open(attachment[:url_path]).read
                                           else
                                             Base64.decode64(attachment[:file_content])
                                           end
    end
    # rubocop:enable Security/Open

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
