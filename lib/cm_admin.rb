require 'zeitwerk'
require 'slim'
require 'cm_admin/version'
require 'cm_admin/engine'
require 'cm_admin/model'
require 'cm_admin/view_helpers'
require 'cm_admin/utils'
require 'cm_admin/configuration'
require 'cm_admin/migration_checker'
require 'cm_admin/delivery_providers/email'
require 'cm_admin/delivery_providers/gupshup'
require 'rails_charts'

ActiveSupport.on_load(:active_record) do
  module ActiveRecord
    class Base
      def self.cm_admin(&block)
        # skip initialization for db migrate task.
        return if db_task_running? || assets_task_running?

        include(CmActionTextAttachable)
        CmAdmin.initialize_model(self, &block)
      end

      def self.db_task_running?
        defined?(Rake) && Rake.methods.include?(:application) &&
          Rake.application&.top_level_tasks&.any? { |task| task.include?('db:') && task != 'db:seed' }
      end

      def self.assets_task_running?
        defined?(Rake) && Rake.methods.include?(:application) &&
          Rake.application&.top_level_tasks&.any? { |task| task.include?('assets:') }
      end
    end
  end
end

module CmAdmin
  # autoload :Model, 'cm_admin/model'
  # autoload :ViewHelpers, 'cm_admin/view_helpers'

  class Error < StandardError; end

  class << self
    def configure
      # instance_eval(&block)
      @config ||= Configuration.new
      yield(@config)
    end

    def config
      @config ||= Configuration.new
    end

    def initialize_model(entity, &)
      return unless entity.is_a?(Class)

      CmAdmin::Model.delete_entity(entity.name) if CmAdmin::Model.find_by({ name: entity.name })

      config.cm_admin_models << CmAdmin::Model.new(entity, &)
    end

    # Sends an email using the CmAdmin email system
    #
    # @param to [String], [Array<String>] The recipient email address (required)
    # @param cc [String, Array<String>, nil] Carbon copy recipients
    # @param bcc [String, Array<String>, nil] Blind carbon copy recipients
    # @param reply_to [String, nil] Reply-to email address
    # @param subject [String] The email subject line (required)
    # @param body [String, nil] The email body content
    # @param from [String, nil] The sender email address
    # @param from_name [String, nil] The sender display name
    # @param template [Symbol] The email template to use (default: :standard)
    # @param partial_file_path [String, nil] Path to a partial template file
    # @param partial_locals [Hash] Local variables for the partial template
    # @param button_text [String, nil] Text for an action button in the email
    # @param button_link [String, nil] URL for the action button
    # @param attachments [Array<Hash>] Email attachments with filename and content
    # @param button_background_color [String, nil] Background color for the action button
    # @param message_id [String, nil] Custom Message-ID header
    # @param in_reply_to [String, nil] In-Reply-To header for threading
    # @param references [String, nil] References header for threading
    # @param full_width [Boolean] Whether to use full-width layout (true) or contained 620px centered layout (false). Default: false
    #
    # @example Basic email
    #   CmAdmin.send_email(
    #     to: "user@example.com",
    #     subject: "Welcome!",
    #     body: "Welcome to our service"
    #   )
    #
    # @example Email with CC and BCC
    #   CmAdmin.send_email(
    #     to: "user@example.com",
    #     cc: "manager@example.com",
    #     bcc: ["admin@example.com", "audit@example.com"],
    #     subject: "Project Update",
    #     body: "Here's the latest update"
    #   )
    #
    # @return [void]
    def send_email(
      to:,
      subject:,
      cc: nil,
      bcc: nil,
      reply_to: nil,
      body: nil,
      from: nil,
      from_name: nil,
      template: :standard,
      partial_file_path: nil,
      partial_locals: {},
      button_text: nil,
      button_link: nil,
      button_background_color: nil,
      message_id: nil,
      in_reply_to: nil,
      references: nil,
      delivery_method_options: {},
      attachments: [],
      email_template_settings: {},
      logo_url: nil,
      full_width: false,
      record: nil,
      notify_on_failure: true
    )
      record_attributes = if record
                            {
                              module_name: record.class.name,
                              record_type: record.class.name,
                              record_id: record.id,
                              record_url: record_url_for(record)
                            }
                          else
                            {}
                          end

      triggered_by_attributes = if Current.user
                                   {
                                     triggered_by_type: 'user',
                                     triggered_by_id: Current.user.id
                                   }
                                 else
                                   { triggered_by_type: 'system' }
                                end

      SendCmAdminEmailJob.perform_later(
        to: to,
        cc: cc,
        bcc: bcc,
        reply_to: reply_to,
        subject: subject,
        body: body,
        from: from,
        from_name: from_name,
        template: template,
        partial_file_path: partial_file_path,
        partial_locals: partial_locals,
        button_text: button_text,
        button_link: button_link,
        attachments: attachments,
        button_background_color: button_background_color,
        message_id: message_id,
        in_reply_to: in_reply_to,
        references: references,
        delivery_method_options: delivery_method_options,
        email_template_settings: email_template_settings,
        logo_url: logo_url,
        full_width: full_width,
        notify_on_failure: notify_on_failure,
        **record_attributes,
        **triggered_by_attributes
      )
    end

    def record_url_for(record)
      record.try(:cm_link) || default_record_url(record)
    end

    def default_record_url(record)
      return unless record && record.id

      be_url = Rails.application.credentials[:be_url]
      return unless be_url

      mount_path = CmAdmin::Engine.mount_path.to_s.delete_prefix('/')
      "#{be_url}/#{mount_path}/#{record.class.name.underscore.pluralize}/#{record.id}"
    end

    def bridge_platform?
      Rails.configuration.x.project_settings.try(:is_bridge_platform) == true
    end

    def send_otp(user:, otp:, template:, channel: nil)
      channel = (channel || config.otp_delivery_channel || :email).to_sym

      case channel
      when :phone
        deliver_otp_via_phone(user:, otp:, template:)
      when :phone_and_email
        deliver_otp_via_email(user:, otp:)
        deliver_otp_via_phone(user:, otp:, template:)
      else
        deliver_otp_via_email(user:, otp:)
      end
    end

    def delivery_channel_for(identifier)
      return config.otp_delivery_channel unless config.otp_delivery_channel == :phone_and_email
      return :phone if identifier.blank?

      identifier.to_s.include?('@') ? :email : :phone
    end

    def deliver_otp_via_email(user:, otp:)
      CmAdmin::DeliveryProviders::Email.new.deliver(user:, otp:)
    rescue StandardError => e
      Rails.logger.error("CmAdmin: OTP email delivery failed: #{e.message}")
    end

    def deliver_otp_via_phone(user:, otp:, template:)
      phone_provider = resolve_delivery_provider(config.otp_delivery_provider)
      if phone_provider.nil?
        Rails.logger.error("CmAdmin: otp_delivery_channel is #{config.otp_delivery_channel} but no otp_delivery_provider configured.")
        return
      end

      phone_provider.deliver(user:, otp:, template:)
    rescue StandardError => e
      Rails.logger.error("CmAdmin: OTP phone delivery failed: #{e.message}")
    end

    def send_otp_email(email:, otp:)
      project_name = Rails.configuration.x.project_settings.name
      CmAdmin.send_email(
        to: email,
        subject: "#{otp} is your OTP for #{project_name}",
        partial_file_path: 'cm_admin/mailers/otp/otp_email',
        partial_locals: { otp: otp, project_name: project_name }
      )
    end

    def resolve_delivery_provider(provider)
      return provider if provider.nil? || provider.respond_to?(:deliver)
      return unless provider.is_a?(Symbol)

      CmAdmin::DeliveryProviders.const_get(provider.to_s.camelize).new
    rescue NameError
      Rails.logger.error("CmAdmin: Unknown otp_delivery_provider :#{provider}. Available: #{available_delivery_providers.join(', ')}")
      nil
    end

    def available_delivery_providers
      CmAdmin::DeliveryProviders.constants(false).map { |c| c.to_s.underscore.to_sym }
    end

    def bridge_project_key
      if Rails.env.development?
        # TODO: figure out a way to define this at once, for both bundle and CM Support
        Rails.application.credentials.dig(:cm_admin, :project_access_key)
      else
        ENV.fetch('BUNDLE_CM___GEMS__COMMUTATUS__COM', nil)
      end
    end
  end
end
