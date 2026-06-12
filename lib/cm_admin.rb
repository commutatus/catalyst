require 'zeitwerk'
require 'slim'
require 'cm_admin/version'
require 'cm_admin/engine'
require 'cm_admin/model'
require 'cm_admin/view_helpers'
require 'cm_admin/utils'
require 'cm_admin/configuration'
require 'cm_admin/migration_checker'
require 'rails_charts'

ActiveSupport.on_load(:active_record) do
  module ActiveRecord
    class Base
      def self.cm_admin(&block)
        # skip initialization for db migrate task or when database is not available.
        return if db_task_running? || assets_task_running? || database_unavailable?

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

      def self.database_unavailable?
        connection.execute('SELECT 1')
        false
      rescue StandardError
        true
      end
    end
  end
end

module CmAdmin
  # autoload :Model, 'cm_admin/model'
  # autoload :ViewHelpers, 'cm_admin/view_helpers'

  class Error < StandardError; end

  class << self
    def configure(&block)
      @config ||= Configuration.new
      @config_block = block

      # If database is ready, execute immediately
      # Otherwise, defer to after ActiveRecord loads
      if database_ready?
        execute_configure_block
      else
        ActiveSupport.on_load(:active_record) { CmAdmin.send(:execute_configure_block) }
      end
    end

    def config
      @config ||= Configuration.new
      # Ensure config block has been executed before returning config
      execute_configure_block if @config_block && !@config_executed
      @config
    end

    private

    def database_ready?
      return false unless defined?(ActiveRecord::Base)

      ActiveRecord::Base.connection.execute('SELECT 1')
      true
    rescue StandardError
      false
    end

    def execute_configure_block
      return unless @config_block && !@config_executed

      @config_block.call(@config)
      @config_executed = true
    end

    public

    def initialize_model(entity, &)
      return unless entity.is_a?(Class)

      # Use direct config access without triggering block execution
      @config ||= Configuration.new
      @config.cm_admin_models.delete_if { |m| m.name == entity.name }
      @config.cm_admin_models << CmAdmin::Model.new(entity, &)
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
      full_width: false
    )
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
        full_width: full_width
      )
    end

    def bridge_platform?
      Rails.configuration.x.project_settings.try(:is_bridge_platform) == true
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
