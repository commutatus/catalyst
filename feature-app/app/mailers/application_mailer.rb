class ApplicationMailer < ActionMailer::Base
  def self.default_from_name
    "#{EnvironmentUtilities.environment_abbreviation}#{Rails.configuration.x.project_settings.name}"
  end
  
  default from: email_address_with_name(Rails.configuration.x.project_settings.default_from_email, default_from_name)
  layout 'mailer'

  def template_model_base
    @template_model_base ||= {
      project_name: Rails.configuration.x.project_settings.name,
      logo_url: Rails.configuration.x.project_settings.logo_url,
      current_year: Date.today.year.to_s
    }
  end

  def postmark_client
    postmark_key = Rails.application.credentials.dig(:postmark, :api_token)
    @postmark_client ||= Postmark::ApiClient.new(postmark_key)
  end
end
