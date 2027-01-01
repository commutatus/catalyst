require "active_support/core_ext/numeric/bytes"
require "catalyst/font_awesome"

module Catalyst
  class Configuration
    VALID_AUTH_METHODS = %i[otp password custom].freeze
    VALID_OTP_DELIVERY_CHANNELS = %i[email phone phone_or_email].freeze
    VALID_CONTENT_SECURITY_POLICY_MODES = %i[report_only enforce off].freeze
    GTM_CONTAINER_ID_FORMAT = /\AGTM-[A-Z0-9]+\z/

    DEFAULT_IMPORT_LIMITS = {
      max_file_size: 20.megabytes,
      max_uncompressed_size: 200.megabytes,
      allowed_extensions: %w[csv tsv xls xlsx].freeze
    }.freeze

    attr_accessor :layout, :included_models, :enable_tracking, :enable_email_logging, :enable_webhook_processing, :project_name, :sidebar,
      :email_template_settings, :display_date_format, :display_datetime_format,
      :display_role_on_sidebar, :global_search_models, :mcp_enabled, :mcp_oauth_enabled, :mcp_oauth_client_metadata_documents, :mcp_system_prompt, :layout_css_files,
      :stylesheet_import_paths, :user_lookup, :count_threshold, :hotwire_native_enabled, :hotwire_native_icons,
      :email_unsubscribe_base_url, :message_id_domain, :default_phone_country, :catalyst_ai_trusted_hosts,
      :catalyst_ai_save_request_payloads, :content_security_policy_sources, :authenticate_with, :allow_unauthenticated,
      :font_awesome_styles
    attr_reader :font_awesome, :import_limits, :cron_jobs, :mcp_max_inline_upload_size, :content_security_policy_mode, :gtm_container_id, :auth_method, :otp_delivery_provider, :otp_delivery_channel, :otp_expiry, :otp_max_attempts
    attr_writer :catalyst_models

    def initialize
      @layout = "admin"
      @included_models = []
      @catalyst_models = []
      @enable_tracking = false
      @gtm_container_id = nil
      @content_security_policy_mode = :report_only
      @content_security_policy_sources = {}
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
      @authenticate_with = :authenticate_user!
      @allow_unauthenticated = false
      @display_date_format = "%b %-d, %Y"
      @display_datetime_format = "%b %-d, %Y, %-I:%M %p"
      @global_search_models = []
      @mcp_enabled = false
      @mcp_oauth_enabled = false
      @mcp_oauth_client_metadata_documents = true
      @mcp_system_prompt = nil
      @mcp_max_inline_upload_size = 25.megabytes
      @layout_css_files = []
      @stylesheet_import_paths = []
      @user_class = "User"
      @user_lookup = method(:default_user_lookup)
      @otp_delivery_provider = nil
      @otp_delivery_channel = :email
      @otp_expiry = 15.minutes
      @otp_max_attempts = 5
      @count_threshold = 50_000
      @import_limits = DEFAULT_IMPORT_LIMITS
      @email_unsubscribe_base_url = nil
      @hotwire_native_enabled = false
      @hotwire_native_icons = {}
      @message_id_domain = nil
      @default_phone_country = "us"
      @cron_jobs = Catalyst::CronJobs.new
      @catalyst_ai_trusted_hosts = []
      @catalyst_ai_save_request_payloads = false
      @catalyst_ai_limits = {}
      @font_awesome = :auto
      @font_awesome_styles = nil
    end

    def catalyst_models
      Catalyst.initialize_pending_models
      @catalyst_models
    end

    # Limits left out keep their default.
    def import_limits=(limits)
      raise ArgumentError, "import_limits must be a Hash, got #{limits.inspect}" unless limits.is_a?(Hash)

      unknown = limits.keys - DEFAULT_IMPORT_LIMITS.keys
      if unknown.any?
        raise ArgumentError, "Unknown import_limits: #{unknown.join(", ")}. Valid limits are: #{DEFAULT_IMPORT_LIMITS.keys.join(", ")}"
      end

      @import_limits = DEFAULT_IMPORT_LIMITS.merge(limits).freeze
    end

    def mcp_max_inline_upload_size=(bytes)
      raise ArgumentError, "mcp_max_inline_upload_size must be a positive number of bytes" unless bytes.is_a?(Integer) && bytes.positive?

      @mcp_max_inline_upload_size = bytes
    end

    def content_security_policy_mode=(mode)
      unless VALID_CONTENT_SECURITY_POLICY_MODES.include?(mode)
        raise ArgumentError, "Invalid content_security_policy_mode: #{mode}. Valid options are: #{VALID_CONTENT_SECURITY_POLICY_MODES.join(", ")}"
      end

      @content_security_policy_mode = mode
    end

    def font_awesome=(mode)
      unless Catalyst::FontAwesome::MODES.include?(mode)
        raise ArgumentError, "Invalid font_awesome: #{mode.inspect}. Valid options are: #{Catalyst::FontAwesome::MODES.join(", ")}"
      end

      @font_awesome = mode
    end

    def gtm_container_id=(container_id)
      container_id = container_id.presence
      if container_id && !GTM_CONTAINER_ID_FORMAT.match?(container_id)
        raise ArgumentError, "Invalid gtm_container_id: #{container_id.inspect}. Expected an ID like \"GTM-ABC1234\"."
      end

      @gtm_container_id = container_id
    end

    def gtm_enabled?
      enable_tracking.present? && gtm_container_id.present?
    end

    def catalyst_ai_limits
      Catalyst::BotUsageLimits::DEFAULTS.merge(@catalyst_ai_limits)
    end

    def catalyst_ai_limits=(limits)
      unknown = limits.keys - Catalyst::BotUsageLimits::DEFAULTS.keys
      raise ArgumentError, "Unknown catalyst_ai_limits: #{unknown.join(", ")}" if unknown.any?

      @catalyst_ai_limits = limits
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

    def otp_expiry=(duration)
      raise ArgumentError, "otp_expiry must be a positive duration, such as 10.minutes" unless duration.is_a?(ActiveSupport::Duration) && duration.positive?

      @otp_expiry = duration
    end

    def otp_max_attempts=(attempts)
      raise ArgumentError, "otp_max_attempts must be a positive number" unless attempts.is_a?(Integer) && attempts.positive?

      @otp_max_attempts = attempts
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

    def user_class=(klass)
      @user_class = klass.to_s
    end

    def user_class
      @user_class.constantize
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
