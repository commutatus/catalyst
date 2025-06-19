module EnvironmentUtilities
  extend ActiveSupport::Concern

  def self.environment_abbreviation
    case Rails.env
    when 'development'
      '[DEV] '
    when 'staging'
      '[STG] '
    when 'production'
      ''
    else
      "[#{Rails.env}] "
    end
  end
end
