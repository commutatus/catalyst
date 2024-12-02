class ApplicationMailer < ActionMailer::Base
  default from: 'mkv@commutatus.com' # TODO: StarterPack - Replace me.
  layout 'mailer'

  @@postmark_key = Rails.application.credentials.dig(:postmark, :api_token)
  @@environment_prefix = case Rails.env
                         when 'development'
                           '[DEV] '
                         when 'staging'
                           '[STG] '
                         when 'production'
                           ''
                         else
                           "[#{Rails.env}]"
                         end
  @@from_email = "#{@@environment_prefix}#{Rails.configuration.x.project_settings.name}<#{Rails.application.credentials.dig(:postmark, :from_email)}>"
  @@postmark_client = Postmark::ApiClient.new(@@postmark_key)
  @@template_model_base = {
    project_name: Rails.configuration.x.project_settings.name,
    logo_url: Rails.configuration.x.project_settings.logo_url,
    current_year: Date.today.year.to_s
  }
end
