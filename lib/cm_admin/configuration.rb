module CmAdmin
  class Configuration
    VALID_AUTH_METHODS = %i[otp password custom].freeze
    VALID_OTP_DELIVERY_CHANNELS = %i[email phone phone_or_email].freeze

    attr_accessor :layout, :included_models, :enable_tracking, :enable_email_logging, :enable_webhook_processing, :project_name, :sidebar,
      :email_template_settings, :display_date_format, :display_datetime_format,
      :display_role_on_sidebar, :global_search_models, :mcp_enabled, :mcp_system_prompt, :layout_css_files,
      :stylesheet_import_paths, :use_catalyst_otp, :user_lookup
    attr_reader :auth_method, :otp_delivery_provider, :otp_delivery_channel
    attr_writer :user_class

    def initialize
      @layout = "admin"
      @included_models = []
      @cm_admin_models = []
      @enable_tracking = false
      @enable_email_logging = false
      @enable_webhook_processing = false
      @project_name = ""
      @sidebar = []
      @display_role_on_sidebar = true
      @email_template_settings = {
        show_copyright: true,
        footer_content: nil
      }.with_indifferent_access
      @auth_method = :otp
      @display_date_format = "M d, Y"
      @display_datetime_format = "M d, Y, h:i K"
      @global_search_models = []
      @mcp_enabled = false
      @mcp_system_prompt = nil
      @layout_css_files = []
      @stylesheet_import_paths = []
      @use_catalyst_otp = false
      @user_class = "User"
      @user_lookup = method(:default_user_lookup)
      @otp_delivery_provider = nil
      @otp_delivery_channel = :email
    end

    def cm_admin_models
      CmAdmin.initialize_pending_models
      @cm_admin_models
    end

    def cm_admin_models=(models)
      @cm_admin_models = models
      @cm_admin_models_by_name = nil
    end

    def add_cm_admin_model(model)
      cm_admin_models << model
      @cm_admin_models_by_name = nil
      model
    end

    def remove_cm_admin_model(name)
      removed = cm_admin_models.reject! { |model| model.name == name }
      @cm_admin_models_by_name = nil if removed
      removed
    end

    # Constant-time lookup used on hot rendering paths (sidebar, tables).
    def cm_admin_models_by_name
      @cm_admin_models_by_name ||= cm_admin_models.index_by(&:name)
    end

    def auth_method=(method)
      unless VALID_AUTH_METHODS.include?(method)
        raise ArgumentError, "Invalid auth_method: #{method}. Valid options are: #{VALID_AUTH_METHODS.join(", ")}"
      end

      @auth_method = method
    end

    def otp_delivery_channel=(channel)
      unless VALID_OTP_DELIVERY_CHANNELS.include?(channel)
        raise ArgumentError, "Invalid otp_delivery_channel: #{channel}. Valid options are: #{VALID_OTP_DELIVERY_CHANNELS.join(", ")}"
      end

      @otp_delivery_channel = channel
    end

    def otp_delivery_provider=(provider)
      if provider.nil?
        @otp_delivery_provider = nil
        return
      end

      unless provider.is_a?(Symbol) || provider.respond_to?(:deliver)
        raise ArgumentError, "otp_delivery_provider must be a Symbol (e.g. :gupshup) or an object responding to #deliver"
      end

      @otp_delivery_provider = provider
    end

    def user_class
      @user_class = @user_class.constantize if @user_class.is_a?(String)

      @user_class
    end

    private

    def default_user_lookup(identifier)
      case otp_delivery_channel
      when :phone
        find_user_by_phone(identifier)
      when :email
        user_class.find_by(email: identifier)
      else
        user_class.find_by(email: identifier) || find_user_by_phone(identifier)
      end
    end

    def find_user_by_phone(identifier)
      return if identifier.blank?

      user = user_class.find_by(phone_number: identifier)
      return user if user

      digits = identifier.gsub(/\D/, "")
      return if digits.blank?

      user_class.where("phone_number LIKE ?", "%#{digits}").first
    end
  end
end
