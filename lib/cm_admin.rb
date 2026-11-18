require "zeitwerk"
require "slim"
require "ar_lazy_preload"
require "view_component"
require "cm_admin/version"
require "cm_admin/engine"
require "cm_admin/authorization"
require "cm_admin/model"
require "cm_admin/route_helper"
require "cm_admin/view_helpers"
require "cm_admin/utils"
require "cm_admin/configuration"
require "cm_admin/airbrake_error_subscriber"
require "cm_admin/migration_checker"
require "cm_admin/migration_installer"
require "cm_admin/config_deploy_sync"
require "cm_admin/platform_settings"
require "cm_admin/filter_conditions"
require "cm_admin/record_relation"
require "cm_admin/delivery_providers/email"
require "cm_admin/delivery_providers/gupshup"
require "rails_charts"

ActiveSupport.on_load(:active_record) do
  ActiveRecord::Relation.include CmAdmin::RecordRelation
  ActiveRecord::Base.singleton_class.delegate :fast_count, to: :all

  ActiveRecord::Base.class_eval do
    extend CmAdmin::FilterConditions

    # Wrap PaperTrail's `has_paper_trail` so cm-admin can automatically
    # attach `action_type` and `action_name` audit metadata sourced from
    # `CmCurrent`. This lets every CRUD and custom-action mutation be
    # queried as a first-class dimension on the `versions` table without
    # developers repeating `meta:` configuration on every model.
    #
    # Meta is only injected when the host app's `versions` table actually
    # has the `action_type` / `action_name` columns (added by the
    # `cm_admin:add_audit_metadata_to_versions` generator), so apps that
    # haven't run it are not broken. Developer-supplied meta keys for
    # `action_type` / `action_name` are always respected.
    def self.has_paper_trail(options = {}, **keyword_options, &block)
      options = options.merge(keyword_options)
      if cm_admin_audit_metadata_available?
        existing_meta = options[:meta] || {}
        injected_meta = {
          action_type: ->(_record) { ::CmCurrent.action_type },
          action_name: ->(_record) { ::CmCurrent.action_name }
        }
        options[:meta] = injected_meta.merge(existing_meta)
      end
      super(options, &block)
    end

    def self.cm_admin_audit_metadata_available?
      return false unless defined?(::PaperTrail::Version)
      return false unless ::PaperTrail::Version.table_exists?

      ::PaperTrail::Version.column_names.include?("action_type") &&
        ::PaperTrail::Version.column_names.include?("action_name")
    rescue ::ActiveRecord::NoDatabaseError, ::ActiveRecord::ConnectionNotEstablished
      false
    end

    def self.cm_admin(&block)
      # skip initialization for db migrate task.
      return if db_task_running? || assets_task_running?

      include(CmActionTextAttachable)

      CmAdmin.defer_model_initialization(self, &block)
    end

    def self.db_task_running?
      defined?(Rake) && Rake.methods.include?(:application) &&
        Rake.application&.top_level_tasks&.any? { |task| task.include?("db:") && task != "db:seed" }
    end

    def self.assets_task_running?
      defined?(Rake) && Rake.methods.include?(:application) &&
        Rake.application&.top_level_tasks&.any? { |task| task.include?("assets:") }
    end
  end
end

module CmAdmin
  # autoload :Model, 'cm_admin/model'
  # autoload :ViewHelpers, 'cm_admin/view_helpers'

  class Error < StandardError; end

  ERROR_SOURCE = "cm_admin"

  def self.report_error(error, **context)
    Rails.error.report(error, source: ERROR_SOURCE, context:)
  end

  def self.deprecator
    @deprecator ||= ActiveSupport::Deprecation.new("9.0", "cm-admin")
  end

  def self.disallow_deprecations_in_development(env = Rails.env)
    return unless env.development?

    deprecator.disallowed_behavior = :raise
    deprecator.disallowed_warnings = :all
  end

  class << self
    # Configuration blocks called while the app is still booting are deferred
    # until the engine's to_prepare hook, so the host initializer can reference
    # app models (e.g. `config.included_models = [User]`) regardless of its
    # filename or load order. Deferred blocks are replayed on every code reload
    # so the model references never go stale in development.
    #
    # A host that wraps CmAdmin.configure in `Rails.application.reloader.to_prepare`
    # re-registers the same block on each reload; it is replaced rather than run
    # twice, since the engine's to_prepare hook runs right after it.
    def configure(&block)
      key = block.source_location
      if !@configuration_prepared || deferred_configurations.key?(key)
        deferred_configurations[key] = block
      else
        yield(config)
      end
    end

    def apply_deferred_configuration!
      @configuration_prepared = true
      deferred_configurations.each_value { |block| block.call(config) }
    end

    def deferred_configurations
      @deferred_configurations ||= {}
    end

    def config
      @config ||= Configuration.new
    end

    # Registers a DSL block that any model's cm_admin configuration can reuse with `use_block`.
    # Define shared blocks in an initializer so they exist before models are configured.
    # @example
    #   CmAdmin.define_block :timestamps do |label: "Log Details"|
    #     cm_section label do
    #       field :created_at, field_type: :date
    #       field :updated_at, field_type: :date
    #     end
    #   end
    def define_block(name, &block)
      raise ArgumentError, "CmAdmin.define_block(:#{name}) needs a block" unless block

      name = name.to_sym
      existing = reusable_blocks[name]
      if existing && existing.source_location != block.source_location
        raise ArgumentError, "cm_admin block :#{name} is already defined at #{existing.source_location.join(":")}"
      end

      reusable_blocks[name] = block
    end

    def find_block(name)
      reusable_blocks.fetch(name.to_sym) do
        raise CmAdmin::Error, "Undefined cm_admin block :#{name}. Register it with CmAdmin.define_block(:#{name}) in an initializer."
      end
    end

    def reusable_blocks
      @reusable_blocks ||= {}
    end

    # The cm_admin block is evaluated once the model's class body has finished
    # loading, so it sees enums and other macros declared after the CmAdmin
    # concern is included. Autoloaded models are initialized from the Zeitwerk
    # on_load hook (see engine.rb); anything still pending is initialized the
    # first time the registered models are read.
    def defer_model_initialization(entity, &block)
      pending_models[entity] = block
    end

    def initialize_pending_model(entity)
      return if CmAdmin::Engine.excluded_process_running?

      block = pending_models.delete(entity)
      initialize_model(entity, &block) if block
    end

    def initialize_pending_models
      return if CmAdmin::Engine.excluded_process_running?

      initialize_pending_model(pending_models.each_key.first) until pending_models.empty?
    end

    def pending_models
      @pending_models ||= {}.compare_by_identity
    end

    def initialize_model(entity, &)
      return unless entity.is_a?(Class)

      CmAdmin::Model.delete_entity(entity.name) if CmAdmin::Model.find_by({name: entity.name})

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
          triggered_by_type: "user",
          triggered_by_id: Current.user.id
        }
      else
        {triggered_by_type: "system"}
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
      return unless record&.id

      be_url = Rails.application.credentials[:be_url]
      return unless be_url

      mount_path = CmAdmin::Engine.mount_path.to_s.delete_prefix("/")
      "#{be_url}/#{mount_path}/#{record.class.name.underscore.pluralize}/#{record.id}"
    end

    def bridge_platform?
      Rails.configuration.x.project_settings.try(:is_bridge_platform) == true
    end

    def bridge_project_key
      if Rails.env.development?
        # TODO: figure out a way to define this at once, for both bundle and CM Support
        Rails.application.credentials.dig(:cm_admin, :project_access_key)
      else
        ENV.fetch("BUNDLE_CM___GEMS__COMMUTATUS__COM", nil)
      end
    end
  end
end
