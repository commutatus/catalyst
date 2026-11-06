module EnvironmentHelper
  module_function

  def env_prefix
    case Rails.env
    when "development"
      "[DEV] "
    when "staging"
      "[STG] "
    when "production"
      ""
    else
      "[#{Rails.env&.upcase}] "
    end
  end

  def self.included(base)
    base.extend ClassMethods
  end

  module ClassMethods
    def env_prefix
      EnvironmentHelper.env_prefix
    end
  end
end
