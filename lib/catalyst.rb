require "digest"
require "zeitwerk"
require "slim"
require "ar_lazy_preload"
require "view_component"
require "catalyst/version"
require "catalyst/dsl_constants"
require "catalyst/upgrade/legacy_names"
require "catalyst/upgrade/class_name_backfill"
require "catalyst/upgrade/compatibility_views"
require "catalyst/engine"
require "catalyst/authorization"
require "catalyst/model"
require "catalyst/form_definition"
require "catalyst/field_options"
require "catalyst/form_params"
require "catalyst/parent_link"
require "catalyst/route_helper"
require "catalyst/view_helpers"
require "catalyst/utils"
require "catalyst/cron_jobs"
require "catalyst/configuration"
require "catalyst/airbrake_error_subscriber"
require "catalyst/upgrade/migration_checker"
require "catalyst/upgrade/migration_installer"
require "catalyst/upgrade/cron_job_report"
require "catalyst/config_deploy_sync"
require "catalyst/mobile_sync"
require "catalyst/platform_settings"
require "catalyst/filter_conditions"
require "catalyst/record_relation"
require "catalyst/hotwire_native/font_awesome_icon"
require "catalyst/hotwire_native/tab_icon"
require "catalyst/hotwire_native/path_configuration"
require "catalyst/delivery_providers/email"
require "catalyst/delivery_providers/gupshup"

ActiveSupport.on_load(:active_job) do
  ActiveJob::Base.singleton_class.prepend Catalyst::Upgrade::LegacyNames::ActiveJobDeserialize
end

ActiveSupport.on_load(:action_mailer) do
  ActionMailer::MailDeliveryJob.prepend Catalyst::Upgrade::LegacyNames::MailDeliveryMailer
end

GlobalID.prepend Catalyst::Upgrade::LegacyNames::GlobalIdModelClass if defined?(GlobalID)

ActiveSupport.on_load(:active_record) do
  ActiveRecord::Relation.include Catalyst::RecordRelation
  ActiveRecord::Base.singleton_class.prepend Catalyst::Upgrade::LegacyNames::PolymorphicNames
  ActiveRecord::Base.singleton_class.prepend Catalyst::Upgrade::LegacyNames::ModelName
  ActiveRecord::Base.singleton_class.delegate :fast_count, to: :all

  ActiveRecord::Base.class_eval do
    extend Catalyst::FilterConditions

    # Wrap PaperTrail's `has_paper_trail` so Catalyst can automatically
    # attach `action_type` and `action_name` audit metadata sourced from
    # `Catalyst::Current`. This lets every CRUD and custom-action mutation be
    # queried as a first-class dimension on the `versions` table without
    # developers repeating `meta:` configuration on every model.
    #
    # Meta is only injected when the host app's `versions` table actually
    # has the `action_type` / `action_name` columns (added by the
    # `catalyst:add_audit_metadata_to_versions` generator), so apps that
    # haven't run it are not broken. Developer-supplied meta keys for
    # `action_type` / `action_name` are always respected.
    def self.has_paper_trail(options = {}, **keyword_options, &block)
      options = options.merge(keyword_options)
      if catalyst_audit_metadata_available?
        existing_meta = options[:meta] || {}
        injected_meta = {
          action_type: ->(_record) { ::Catalyst::Current.action_type },
          action_name: ->(_record) { ::Catalyst::Current.action_name }
        }
        options[:meta] = injected_meta.merge(existing_meta)
      end
      super(options, &block)
    end

    def self.catalyst_audit_metadata_available?
      return false unless defined?(::PaperTrail::Version)
      return false unless ::PaperTrail::Version.table_exists?

      ::PaperTrail::Version.column_names.include?("action_type") &&
        ::PaperTrail::Version.column_names.include?("action_name")
    rescue ::ActiveRecord::NoDatabaseError, ::ActiveRecord::ConnectionNotEstablished
      false
    end

    # Lets any model declare a state machine without including Catalyst::StateMachine first. When another gem
    # (such as state_machines) also defines `state_machine`, its version is called instead, whichever loaded
    # first; include the concern in a model to use Catalyst's there.
    def self.state_machine(...)
      return super if defined?(super)

      include(Catalyst::StateMachine) unless include?(Catalyst::StateMachine)
      state_machine(...)
    end

    def self.catalyst(&block)
      Catalyst::StateMachine::Collector.collect(self, &block)

      return if assets_task_running?

      include(Catalyst::ActionTextAttachable) unless db_task_running?

      Catalyst.defer_model_initialization(self, &block)
    end

    def self.db_task_running?
      defined?(Rake) && Rake.methods.include?(:application) &&
        Rake.application&.top_level_tasks&.any? do |task|
          (task.include?("db:") && task != "db:seed") || task == "catalyst:install_migrations"
        end
    end

    def self.assets_task_running?
      defined?(Rake) && Rake.methods.include?(:application) &&
        Rake.application&.top_level_tasks&.any? { |task| task.include?("assets:") }
    end
  end
end

module Catalyst
  # autoload :Model, 'catalyst/model'
  # autoload :ViewHelpers, 'catalyst/view_helpers'

  class Error < StandardError; end

  class AuthenticationNotConfiguredError < Error; end
  class NotAuthorizedError < Error; end

  ERROR_SOURCE = "catalyst"
  ACTION_NOTIFICATION = "action.catalyst"

  def self.report_error(error, **context)
    Rails.error.report(error, source: ERROR_SOURCE, context:)
  end

  def self.deprecator
    @deprecator ||= ActiveSupport::Deprecation.new("10.0", "catalyst")
  end

  def self.disallow_deprecations_in_development(env = Rails.env)
    return unless env.development?

    deprecator.disallowed_behavior = :raise
    deprecator.disallowed_warnings = :all
  end

  def self.default_per_page
    defined?(::DEFAULT_PER_PAGE) ? ::DEFAULT_PER_PAGE : 20
  end

  class << self
    # Configuration blocks called while the app is still booting are deferred
    # until the engine's to_prepare hook, so the host initializer can reference
    # app models (e.g. `config.included_models = [User]`) regardless of its
    # filename or load order. Deferred blocks are replayed on every code reload
    # so the model references never go stale in development.
    #
    # A host that wraps Catalyst.configure in `Rails.application.reloader.to_prepare`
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

    # The catalyst block is evaluated once the model's class body has finished
    # loading, so it sees enums and other macros declared after the Catalyst
    # concern is included. Autoloaded models are initialized from the Zeitwerk
    # on_load hook (see engine.rb); anything still pending is initialized the
    # first time the registered models are read. In db: tasks and generators they stay
    # pending until register_models! is called.
    def defer_model_initialization(entity, &block)
      pending_models[entity] = block
    end

    def initialize_pending_model(entity)
      initialize_model(entity, &pending_models.delete(entity)) if pending_models.key?(entity) && !model_initialization_skipped?
    end

    def initialize_pending_models
      register_pending_models unless pending_models.empty? || model_initialization_skipped?
    end

    # db: tasks and generators skip registration at boot, as the tables may not exist yet: call this once they do.
    def register_models!
      apply_deferred_configuration! unless @configuration_prepared
      register_pending_models
    end

    def pending_models
      @pending_models ||= {}.compare_by_identity
    end

    def initialize_model(entity, &)
      return unless entity.is_a?(Class)

      Catalyst::Model.delete_entity(entity.name) if Catalyst::Model.find_by({name: entity.name})
      ensure_unique_singular_route_key!(entity)

      config.catalyst_models << Catalyst::Model.new(entity, &)
    end

    def model_initialization_skipped?
      Catalyst::Engine.excluded_process_running? || ActiveRecord::Base.db_task_running?
    end

    def register_pending_models
      until pending_models.empty?
        entity, block = pending_models.shift
        initialize_model(entity, &block)
      end
    end

    def ensure_unique_singular_route_key!(entity)
      singular_route_key = Catalyst::Model.singular_route_key_for(entity.name)
      clash = Catalyst::Model.find_by_singular_route_key(singular_route_key)
      return unless clash

      raise Catalyst::Error, "#{entity.name} and #{clash.name} both map to the admin name #{singular_route_key}, " \
        "so they would share routes, a controller and MCP tools. Rename one of them."
    end

    # Sends an email using the Catalyst email system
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
    # @param thread_identifier [ActiveRecord::Base, String, Symbol, nil] When set, automatically generates
    #   threading headers (Message-ID, In-Reply-To, References) so all emails sharing this identifier
    #   group into one thread per recipient. Accepts a record, a string key, a symbol, or a full
    #   message ID. Explicit message_id/in_reply_to/references params take precedence.
    # @param full_width [Boolean] Whether to use full-width layout (true) or contained 620px centered layout (false). Default: false
    #
    # @example Basic email
    #   Catalyst.send_email(
    #     to: "user@example.com",
    #     subject: "Welcome!",
    #     body: "Welcome to our service"
    #   )
    #
    # @example Email with CC and BCC
    #   Catalyst.send_email(
    #     to: "user@example.com",
    #     cc: "manager@example.com",
    #     bcc: ["admin@example.com", "audit@example.com"],
    #     subject: "Project Update",
    #     body: "Here's the latest update"
    #   )
    #
    # @example Threaded email (per-record grouping)
    #   Catalyst.send_email(
    #     to: "user@example.com",
    #     subject: "Application Instructions",
    #     thread_identifier: applicant_profile,
    #     body: "..."
    #   )
    #
    # @example Threaded email (custom grouping key)
    #   Catalyst.send_email(
    #     to: "user@example.com",
    #     subject: "Application Instructions",
    #     thread_identifier: "lease-application-42",
    #     body: "..."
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
      thread_identifier: nil,
      notify_on_failure: true,
      email_purpose: :transactional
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

      triggered_by_attributes = if ::Current.user
        {
          triggered_by_type: "user",
          triggered_by_id: ::Current.user.id
        }
      else
        {triggered_by_type: "system"}
      end

      threading_headers = if thread_identifier && message_id.nil? && in_reply_to.nil? && references.nil?
        build_threading_headers(thread_identifier, to)
      else
        {message_id: message_id, in_reply_to: in_reply_to, references: references}
      end

      Catalyst::SendEmailJob.perform_later(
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
        message_id: threading_headers[:message_id],
        in_reply_to: threading_headers[:in_reply_to],
        references: threading_headers[:references],
        delivery_method_options: delivery_method_options,
        email_template_settings: email_template_settings,
        logo_url: logo_url,
        full_width: full_width,
        notify_on_failure: notify_on_failure,
        email_purpose: email_purpose.presence&.to_s || "transactional",
        **record_attributes,
        **triggered_by_attributes
      )
    end

    def record_url_for(record)
      record.try(:ct_link) || default_record_url(record)
    end

    def build_threading_headers(thread_identifier, recipients)
      recipient = Array(recipients).first.to_s.downcase
      root_id = normalize_thread_identifier(thread_identifier, recipient)

      if first_notification_sent?(root_id)
        {in_reply_to: root_id, references: root_id}
      else
        {message_id: root_id, references: root_id}
      end
    end

    def normalize_thread_identifier(identifier, recipient_email)
      return identifier if identifier.is_a?(String) && identifier.match?(/<.+@.+>/)

      domain = Catalyst.config.message_id_domain
      unless domain
        raise Catalyst::Error, "Catalyst.config.message_id_domain must be set to use thread_identifier. " \
                               "Set it in your Catalyst initializer, e.g. `config.message_id_domain = 'ct-message-ids.yourdomain.com'`"
      end

      key = case identifier
      when ActiveRecord::Base
        "#{identifier.class.name.underscore}-#{identifier.id}"
      when String
        identifier
      when Symbol
        identifier.to_s
      else
        raise ArgumentError, "thread_identifier must be an ActiveRecord record, String, or Symbol"
      end

      recipient_key = Digest::SHA256.hexdigest(recipient_email.strip.downcase)
      "<#{key}-#{recipient_key}@#{domain}>"
    end

    def first_notification_sent?(root_id)
      return false unless Catalyst.config.enable_email_logging

      Catalyst::EmailLog
        .where(references: root_id)
        .where.not(sent_at: nil)
        .exists?
    end

    def default_record_url(record)
      return unless record&.id

      be_url = Rails.application.credentials[:be_url]
      return unless be_url

      mount_path = Catalyst::Engine.mount_path.to_s.delete_prefix("/")
      "#{be_url}/#{mount_path}/#{Catalyst::Model.route_key_for(record.class.name)}/#{record.id}"
    end

    def bridge_platform?
      Rails.configuration.x.project_settings.try(:is_bridge_platform) == true
    end

    def bridge_project_key
      if Rails.env.development?
        # TODO: figure out a way to define this at once, for both bundle and CM Support
        Rails.application.credentials.dig(:catalyst, :project_access_key) ||
          Rails.application.credentials.dig(:cm_admin, :project_access_key)
      else
        ENV["BUNDLE_GEMS__BETTERPLATFORMS__DEV"] || ENV["BUNDLE_CM___GEMS__COMMUTATUS__COM"]
      end
    end
  end
end
