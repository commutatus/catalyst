module Catalyst
  module Upgrade
    # The Catalyst name for every Catalyst name a host app can reference. The rename must use exactly
    # these names, since this table is what the codemod rewrites host code to.
    module Names
      MODELS = {
        "ApiToken" => "Catalyst::ApiToken",
        "CmComment" => "Catalyst::Comment",
        "CmCronJob" => "Catalyst::CronJob",
        "CmCronJobLog" => "Catalyst::CronJobLog",
        "CmCurrent" => "Catalyst::Current",
        "CmEmailLog" => "Catalyst::EmailLog",
        "CmIndexPreference" => "Catalyst::IndexPreference",
        "CmNotifiable" => "Catalyst::Notifiable",
        "CmOauthClient" => "Catalyst::OauthClient",
        "CmOauthGrant" => "Catalyst::OauthGrant",
        "CmOauthToken" => "Catalyst::OauthToken",
        "CmPermission" => "Catalyst::Permission",
        "CmPlatformSetting" => "Catalyst::PlatformSetting",
        "CmPrompt" => "Catalyst::Prompt",
        "CmRole" => "Catalyst::Role",
        "CmSupportTicket" => "Catalyst::SupportTicket",
        "CmSupportTicketEmployee" => "Catalyst::SupportTicketEmployee",
        "CmUserMention" => "Catalyst::UserMention",
        "CmWebhookEvent" => "Catalyst::WebhookEvent",
        "CtBotArtifact" => "Catalyst::BotArtifact",
        "CtBotConversation" => "Catalyst::BotConversation",
        "CtBotMessage" => "Catalyst::BotMessage",
        "CtBotTranscription" => "Catalyst::BotTranscription",
        "CtEmailUnsubscription" => "Catalyst::EmailUnsubscription",
        "CtFileExport" => "Catalyst::FileExport",
        "CtFileImport" => "Catalyst::FileImport",
        "CtFormDraft" => "Catalyst::FormDraft",
        "CtPageView" => "Catalyst::PageView",
        "CtScheduledQuery" => "Catalyst::ScheduledQuery",
        "CtScheduledQueryLog" => "Catalyst::ScheduledQueryLog",
        "CtUserGroup" => "Catalyst::UserGroup",
        "OtpRequest" => "Catalyst::OtpRequest",
        "RubyLlmUsage" => "Catalyst::RubyLlmUsage",
        "Translation" => "Catalyst::Translation"
      }.freeze

      OTHER_CONSTANTS = {
        "CmActionTextAttachable" => "Catalyst::ActionTextAttachable",
        "CmAdminCssBundler" => "Catalyst::CssBundler",
        "CmAdminMailer" => "Catalyst::Mailer",
        "CmCommentNotifiable" => "Catalyst::Customisation::Comment",
        "CmComments" => "Catalyst::Comments",
        "CtBotAgent" => "Catalyst::BotAgent",
        "CtBotMcp" => "Catalyst::BotMcp",
        "CtBotReplyJob" => "Catalyst::BotReplyJob",
        "CtBotTranscriptionJob" => "Catalyst::BotTranscriptionJob",
        "SendCmAdminEmailJob" => "Catalyst::SendEmailJob"
      }.freeze

      # Names that are also ordinary words or common class names, so they are only rewritten where
      # Ruby parses them as a constant, never inside strings, comments or templates.
      PLAIN_NAMES = %w[ApiToken OtpRequest RubyLlmUsage Translation].freeze

      API_CONSTANTS = {
        "Contracts::CmApi" => "Catalyst::Api",
        "Contracts::CtApi" => "Catalyst::Api",
        "Blueprints::CmApi" => "Catalyst::Api",
        "Blueprints::CtApi" => "Catalyst::Api",
        "CmApi" => "Catalyst::Api",
        "CtApi" => "Catalyst::Api"
      }.freeze

      ENGINE_CONCERNS = {
        "CmAdmin::ApiToken" => "Catalyst::Admin::ApiToken",
        "CmAdmin::BulkActionProcessor" => "Catalyst::BulkActionProcessor",
        "CmAdmin::CmComment" => "Catalyst::Admin::Comment",
        "CmAdmin::CmCronJob" => "Catalyst::Admin::CronJob",
        "CmAdmin::CmCronJobLog" => "Catalyst::Admin::CronJobLog",
        "CmAdmin::CmEmailLog" => "Catalyst::Admin::EmailLog",
        "CmAdmin::CmPlatformSetting" => "Catalyst::Admin::PlatformSetting",
        "CmAdmin::CmPrompt" => "Catalyst::Admin::Prompt",
        "CmAdmin::CmRole" => "Catalyst::Admin::Role",
        "CmAdmin::CmSupportTicket" => "Catalyst::Admin::SupportTicket",
        "CmAdmin::CmWebhookEvent" => "Catalyst::Admin::WebhookEvent",
        "CmAdmin::CmWebhookEventHandler" => "Catalyst::Customisation::WebhookEvent",
        "CmAdmin::CtBotConversation" => "Catalyst::Admin::BotConversation",
        "CmAdmin::CtBotMessage" => "Catalyst::Admin::BotMessage",
        "CmAdmin::CtBotTranscription" => "Catalyst::Admin::BotTranscription",
        "CmAdmin::CtFileExport" => "Catalyst::Admin::FileExport",
        "CmAdmin::CtFileImport" => "Catalyst::Admin::FileImport",
        "CmAdmin::PaperTrailAssociations" => "Catalyst::PaperTrailAssociations",
        "CmAdmin::RubyLlmUsage" => "Catalyst::Admin::RubyLlmUsage",
        "CmAdmin::Translation" => "Catalyst::Admin::Translation"
      }.freeze

      # Engine tables and the columns named after them.
      TABLES = {
        "cm_comments" => "ct_comments", "cm_cron_job_logs" => "ct_cron_job_logs", "cm_cron_jobs" => "ct_cron_jobs",
        "cm_email_logs" => "ct_email_logs", "cm_index_preferences" => "ct_index_preferences",
        "cm_notifiables" => "ct_notifiables", "cm_oauth_clients" => "ct_oauth_clients",
        "cm_oauth_grants" => "ct_oauth_grants", "cm_oauth_tokens" => "ct_oauth_tokens",
        "cm_permissions" => "ct_permissions", "cm_platform_settings" => "ct_platform_settings",
        "cm_prompts" => "ct_prompts", "cm_roles" => "ct_roles", "cm_roles_ct_user_groups" => "ct_roles_user_groups",
        "cm_support_ticket_employees" => "ct_support_ticket_employees", "cm_support_tickets" => "ct_support_tickets",
        "cm_user_mentions" => "ct_user_mentions", "cm_webhook_events" => "ct_webhook_events"
      }.freeze

      COLUMNS = {
        "cm_role_id" => "ct_role_id", "cm_support_ticket_id" => "ct_support_ticket_id",
        "cm_oauth_client_id" => "ct_oauth_client_id", "cm_oauth_grant_id" => "ct_oauth_grant_id",
        "cm_bridge_ticket_id" => "ct_bridge_ticket_id", "cm_service" => "ct_service",
        "cm_admin_version" => "catalyst_version", "cm_admin_installation_id" => "catalyst_installation_id"
      }.freeze

      DSL_METHODS = %w[cm_show_section cm_section cm_index cm_show cm_new cm_edit cm_destroy cm_dashboard].freeze

      # The spec helpers and the hooks hosts define for them. Only rewritten in specs, so a host's own
      # method that happens to share a name (cm_admin_user, say) elsewhere in the app is left alone.
      TESTING_METHODS = %w[
        cm_admin_access cm_admin_create cm_admin_errors cm_admin_form cm_admin_index cm_admin_offered_actions
        cm_admin_open cm_admin_path cm_admin_record_for cm_admin_request cm_admin_role cm_admin_run
        cm_admin_run_bulk cm_admin_show cm_admin_sign_in cm_admin_update cm_admin_user
      ].freeze

      TESTING_SHARED_EXAMPLES = {
        "valid cm_admin model definitions" => "valid catalyst model definitions",
        "cm_admin pages render" => "catalyst pages render",
        "cm_admin filters" => "catalyst filters",
        "cm_admin access" => "catalyst access",
        "cm_admin records" => "catalyst records",
        "cm_admin full access" => "catalyst full access"
      }.freeze

      ACTION_NOTIFICATION = ["action.cm_admin", "action.catalyst"].freeze

      ADMIN_CONCERNS_DIRECTORY = ["app/models/concerns/cm_admin", "app/models/concerns/catalyst/admin"].freeze

      DIRECTORIES = [
        ADMIN_CONCERNS_DIRECTORY,
        ["app/controllers/cm_admin", "app/controllers/catalyst"],
        ["app/policies/cm_admin", "app/policies/catalyst"],
        ["app/helpers/cm_admin", "app/helpers/catalyst"],
        ["app/components/cm_admin", "app/components/catalyst"],
        ["app/views/cm_admin", "app/views/catalyst"],
        ["app/assets/stylesheets/cm_admin", "app/assets/stylesheets/catalyst"],
        ["app/assets/javascripts/cm_admin", "app/assets/javascripts/catalyst"],
        ["app/assets/images/cm_admin", "app/assets/images/catalyst"],
        ["spec/components/previews/cm_admin", "spec/components/previews/catalyst"],
        ["spec/components/cm_admin", "spec/components/catalyst"],
        ["spec/cm_admin", "spec/catalyst"],
        ["test/cm_admin", "test/catalyst"]
      ].freeze

      FILES = [["config/initializers/cm_admin.rb", "config/initializers/catalyst.rb"]].freeze

      # Host copies shadow the gem's own Devise strategy and model, which the gem registers itself.
      AUTHENTICATABLE_FILES = %w[
        lib/devise/models/cm_admin_authenticatable.rb
        lib/devise/models/catalyst_authenticatable.rb
        lib/devise/strategies/cm_admin_authenticatable.rb
        lib/devise/strategies/catalyst_authenticatable.rb
      ].freeze

      AUTHENTICATABLE_MODULES = %w[cm_admin_authenticatable catalyst_authenticatable].freeze
      AUTHENTICATABLE_CONSTANTS = %w[CmAdminAuthenticatable CatalystAuthenticatable].freeze

      class << self
        def model_file_moves
          MODELS.map do |old_name, new_name|
            ["app/models/#{old_name.underscore}.rb", "app/models/#{new_name.underscore}.rb"]
          end
        end

        def constants
          MODELS.merge(OTHER_CONSTANTS).except(*PLAIN_NAMES)
        end

        def plain_constants
          MODELS.slice(*PLAIN_NAMES)
        end
      end
    end
  end
end
