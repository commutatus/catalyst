module Catalyst
  module Upgrade
    # The Catalyst name for every cm-admin name a host app can reference. The rename must use exactly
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
        "CtFileExport" => "Catalyst::FileExport",
        "CtFileImport" => "Catalyst::FileImport",
        "CtFormDraft" => "Catalyst::FormDraft",
        "CtPageView" => "Catalyst::PageView",
        "CtUserGroup" => "Catalyst::UserGroup",
        "OtpRequest" => "Catalyst::OtpRequest",
        "RubyLlmUsage" => "Catalyst::RubyLlmUsage",
        "Translation" => "Catalyst::Translation"
      }.freeze

      OTHER_CONSTANTS = {
        "CmActionTextAttachable" => "Catalyst::ActionTextAttachable",
        "CmAdminCssBundler" => "Catalyst::CssBundler",
        "CmAdminMailer" => "Catalyst::Mailer",
        "CmApi" => "Catalyst::Api",
        "CmCommentNotifiable" => "Catalyst::CommentNotifiable",
        "CmComments" => "Catalyst::Comments",
        "CtBotAgent" => "Catalyst::BotAgent",
        "CtBotMcp" => "Catalyst::BotMcp",
        "CtBotReplyJob" => "Catalyst::BotReplyJob",
        "CtBotTranscriptionJob" => "Catalyst::BotTranscriptionJob"
      }.freeze

      # Names that are also ordinary words or common class names, so they are only rewritten where
      # Ruby parses them as a constant, never inside strings, comments or templates.
      PLAIN_NAMES = %w[ApiToken OtpRequest RubyLlmUsage Translation].freeze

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
        "CmAdmin::CmWebhookEventHandler" => "Catalyst::WebhookEventHandler",
        "CmAdmin::CtBotConversation" => "Catalyst::Admin::BotConversation",
        "CmAdmin::CtBotMessage" => "Catalyst::Admin::BotMessage",
        "CmAdmin::CtBotTranscription" => "Catalyst::Admin::BotTranscription",
        "CmAdmin::CtFileExport" => "Catalyst::Admin::FileExport",
        "CmAdmin::CtFileImport" => "Catalyst::Admin::FileImport",
        "CmAdmin::PaperTrailAssociations" => "Catalyst::PaperTrailAssociations",
        "CmAdmin::RubyLlmUsage" => "Catalyst::Admin::RubyLlmUsage",
        "CmAdmin::Translation" => "Catalyst::Admin::Translation"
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
        ["spec/components/cm_admin", "spec/components/catalyst"]
      ].freeze

      FILES = [["config/initializers/cm_admin.rb", "config/initializers/catalyst.rb"]].freeze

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
