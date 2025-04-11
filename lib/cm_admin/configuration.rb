module CmAdmin
  class Configuration
    VALID_AUTH_METHODS = %i[otp password custom].freeze

    attr_accessor :layout, :included_models, :cm_admin_models, :enable_tracking, :project_name, :sidebar,
                  :email_template_settings, :auth_method

    def initialize
      @layout = 'admin'
      @included_models = []
      @cm_admin_models = []
      @enable_tracking = false
      @project_name = ''
      @sidebar = []
      @email_template_settings = {
        show_copyright: true,
        footer_content: nil
      }.with_indifferent_access
      @auth_method = :otp
    end

    def auth_method=(method)
      unless VALID_AUTH_METHODS.include?(method)
        raise ArgumentError, "Invalid auth_method: #{method}. Valid options are: #{VALID_AUTH_METHODS.join(', ')}"
      end

      @auth_method = method
    end
  end
end
