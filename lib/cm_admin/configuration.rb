module CmAdmin
  class Configuration
    VALID_AUTH_METHODS = %i[otp password custom].freeze

    attr_accessor :layout, :included_models, :cm_admin_models, :enable_tracking, :enable_email_logging, :project_name, :sidebar,
                  :email_template_settings, :auth_method, :display_date_format, :display_datetime_format,
                  :display_role_on_sidebar, :global_search_models, :mcp_enabled, :layout_css_files,
                  :use_gem_otp, :user_lookup, :otp_delivery_provider, :otp_delivery_channel

    def initialize
      @layout = 'admin'
      @included_models = []
      @cm_admin_models = []
      @enable_tracking = false
      @enable_email_logging = false
      @project_name = ''
      @sidebar = []
      @display_role_on_sidebar = true
      @email_template_settings = {
        show_copyright: true,
        footer_content: nil
      }.with_indifferent_access
      @auth_method = :otp
      @display_date_format = 'M d, Y'
      @display_datetime_format = 'M d, Y, H:i K'
      @global_search_models = []
      @mcp_enabled = false
      @layout_css_files = []
      @use_gem_otp = false
      @user_lookup = ->(identifier) { User.find_by(email: identifier) }
      @otp_delivery_provider = nil
      @otp_delivery_channel = :email
    end

    def auth_method=(method)
      unless VALID_AUTH_METHODS.include?(method)
        raise ArgumentError, "Invalid auth_method: #{method}. Valid options are: #{VALID_AUTH_METHODS.join(', ')}"
      end

      @auth_method = method
    end
  end
end
