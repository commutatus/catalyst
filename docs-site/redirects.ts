// Old URL -> new URL, kept so links from before the docs restructure keep working.
export const redirects: { from: string; to: string }[] = [
  { from: "/docs/AWS/aws", to: "/docs/deployment" },
  {
    from: "/docs/AssociatedRecordHistory",
    to: "/docs/features/record-history",
  },
  { from: "/docs/Changelog", to: "/docs/release-notes" },
  { from: "/docs/Changelog/2026-09", to: "/docs/release-notes/2026-09" },
  { from: "/docs/Changelog/2026-10", to: "/docs/release-notes/2026-10" },
  { from: "/docs/Changelog/2026-11", to: "/docs/release-notes/2026-11" },
  {
    from: "/docs/Deployment/CatalystConfig",
    to: "/docs/deployment/catalyst-config",
  },
  {
    from: "/docs/Deployment/DeployOnHatchbox",
    to: "/docs/deployment/deploy-on-hatchbox",
  },
  {
    from: "/docs/Deployment/HatchboxScripts",
    to: "/docs/deployment/hatchbox-scripts",
  },
  {
    from: "/docs/Deployment/ReleaseChangelog",
    to: "/docs/contributing/release-changelog",
  },
  { from: "/docs/Deployment/ReleaseGem", to: "/docs/contributing/release-gem" },
  { from: "/docs/Deployment/ReviewApps", to: "/docs/contributing/review-apps" },
  { from: "/docs/Features/AddingAlert", to: "/docs/actions/alerts" },
  {
    from: "/docs/Features/AdvancedFilters",
    to: "/docs/filters-search/advanced-filters",
  },
  { from: "/docs/Features/AssociatedSort", to: "/docs/filters-search/sorting" },
  { from: "/docs/Features/BulkAction", to: "/docs/actions/bulk-actions" },
  { from: "/docs/Features/CatalystAi", to: "/docs/features/catalyst-ai" },
  {
    from: "/docs/Features/CmAdminConfiguration",
    to: "/docs/customization/configuration",
  },
  { from: "/docs/Features/CmAdminEmail", to: "/docs/features/email" },
  { from: "/docs/Features/CmAdminWebhooks", to: "/docs/features/webhooks" },
  { from: "/docs/Features/CmDateFormat", to: "/docs/fields/date-format" },
  {
    from: "/docs/Features/CmSelectIntegration",
    to: "/docs/fields/select-options",
  },
  {
    from: "/docs/Features/CommentsAndMentions",
    to: "/docs/features/comments-mentions",
  },
  { from: "/docs/Features/CronJobSetup", to: "/docs/features/cron-jobs" },
  { from: "/docs/Features/CssBundler", to: "/docs/customization/css-bundler" },
  { from: "/docs/Features/CustomAction", to: "/docs/actions/custom-actions" },
  {
    from: "/docs/Features/CustomFilterMethod",
    to: "/docs/filters-search/custom-filter-method",
  },
  {
    from: "/docs/Features/ErrorReporting",
    to: "/docs/features/error-reporting",
  },
  {
    from: "/docs/Features/GlobalSearch",
    to: "/docs/filters-search/global-search",
  },
  { from: "/docs/Features/GroupAction", to: "/docs/actions/group-actions" },
  { from: "/docs/Features/Hotwire", to: "/docs/customization/hotwire" },
  { from: "/docs/Features/Importer", to: "/docs/actions/importer" },
  {
    from: "/docs/Features/LexxyRichTextTemplates",
    to: "/docs/fields/rich-text-templates",
  },
  {
    from: "/docs/Features/ListingSelectTwoAjax",
    to: "/docs/fields/select-options",
  },
  {
    from: "/docs/Features/ListingSelectTwoItems",
    to: "/docs/fields/select-options",
  },
  { from: "/docs/Features/McpServer", to: "/docs/features/mcp-server" },
  {
    from: "/docs/Features/OtpAndAuth",
    to: "/docs/access-control/authentication-otp",
  },
  {
    from: "/docs/Features/PlatformSetting",
    to: "/docs/features/platform-settings",
  },
  {
    from: "/docs/Features/ProgressiveForm",
    to: "/docs/actions/progressive-form",
  },
  { from: "/docs/Features/RoleManagement", to: "/docs/access-control/roles" },
  { from: "/docs/Features/SavedViews", to: "/docs/filters-search/saved-views" },
  {
    from: "/docs/Features/ShowHideContent",
    to: "/docs/fields/conditional-fields",
  },
  {
    from: "/docs/Features/ShowHideWithStimulus",
    to: "/docs/fields/conditional-fields",
  },
  {
    from: "/docs/Features/SupportTicket",
    to: "/docs/features/support-tickets",
  },
  {
    from: "/docs/Features/Translation",
    to: "/docs/customization/translations",
  },
  {
    from: "/docs/Features/dashboard_setup_guide",
    to: "/docs/features/dashboards",
  },
  { from: "/docs/Features/status-tags", to: "/docs/fields/status-badges" },
  { from: "/docs/Generators", to: "/docs/reference/generators" },
  { from: "/docs/HasOneTab", to: "/docs/views/has-one-tab" },
  { from: "/docs/UI", to: "/docs/customization/ui" },
  { from: "/docs/UI/UI", to: "/docs/customization/ui" },
  { from: "/docs/UI/buttons", to: "/docs/customization/ui" },
  { from: "/docs/UI/mixins", to: "/docs/customization/ui/mixins" },
  { from: "/docs/UI/variables", to: "/docs/customization/ui/variables" },
  { from: "/docs/Upgrade Guide", to: "/docs/upgrading" },
  { from: "/docs/Upgrade Guide/v8.0.0", to: "/docs/upgrading/v8.0.0" },
  { from: "/docs/Upgrade Guide/v8.0.3", to: "/docs/upgrading/v8.0.3" },
  { from: "/docs/Upgrade Guide/v8.2.0", to: "/docs/upgrading/v8.2.0" },
  { from: "/docs/Upgrade Guide/v8.2.18", to: "/docs/upgrading/v8.2.18" },
  { from: "/docs/Upgrade Guide/v8.3.3", to: "/docs/upgrading/v8.3.3" },
  { from: "/docs/Upgrade Guide/v8.4.0", to: "/docs/upgrading/v8.4.0" },
  { from: "/docs/Upgrade Guide/v8.4.1", to: "/docs/upgrading/v8.4.1" },
  { from: "/docs/Upgrade Guide/v9.0.0", to: "/docs/upgrading/v9.0.0" },
  { from: "/docs/Upgrade Guide/v9.2.10", to: "/docs/upgrading/v9.2.10" },
  { from: "/docs/Upgrade Guide/v9.2.4", to: "/docs/upgrading/v9.2.4" },
  { from: "/docs/Upgrade Guide/v9.2.5", to: "/docs/upgrading/v9.2.5" },
  { from: "/docs/Upgrade Guide/v9.2.7", to: "/docs/upgrading/v9.2.7" },
  { from: "/docs/Upgrade Guide/v9.2.8", to: "/docs/upgrading/v9.2.8" },
  { from: "/docs/Upgrade Guide/v9.2.9", to: "/docs/upgrading/v9.2.9" },
  { from: "/docs/Upgrade Guide/v9.3.0", to: "/docs/upgrading/v9.3.0" },
  { from: "/docs/Views/DestroyDsl", to: "/docs/views/destroy" },
  { from: "/docs/Views/DslMethods", to: "/docs/reference/dsl-methods" },
  { from: "/docs/Views/EditDsl", to: "/docs/views/edit-page" },
  { from: "/docs/Views/IndexDsl", to: "/docs/views/index-page" },
  { from: "/docs/Views/NestedFormField", to: "/docs/views/nested-form-fields" },
  { from: "/docs/Views/NewDsl", to: "/docs/views/new-page" },
  { from: "/docs/Views/ShowDsl", to: "/docs/views/show-page" },
  { from: "/docs/views/layout", to: "/docs/views/sections" },
  { from: "/docs/Windsurf/windsurf", to: "/docs/contributing/ai-tooling" },
  { from: "/docs/catalyst-setup", to: "/docs/contributing/local-setup" },
  { from: "/docs/cm-graphql", to: "/docs/graphql" },
  { from: "/docs/cm-graphql/EnumHelper", to: "/docs/graphql/enum-helper" },
  { from: "/docs/cm-graphql/ListAPI", to: "/docs/graphql/list-api" },
  {
    from: "/docs/cm-graphql/PagingTypeHelper",
    to: "/docs/graphql/paging-type-helper",
  },
  {
    from: "/docs/cm-graphql/RecaptchaExtension",
    to: "/docs/graphql/recaptcha-extension",
  },
];

// Old URLs that differ from the new ones only by letter case. Their redirect files would overwrite
// the real pages on a case-insensitive filesystem (macOS), so they are only added on case-sensitive
// ones (CI and GitHub Pages).
export const caseOnlyRedirects: { from: string; to: string }[] = [
  { from: "/docs/Deployment", to: "/docs/deployment" },
  { from: "/docs/Features", to: "/docs/features" },
  { from: "/docs/Features/Auditing", to: "/docs/features/auditing" },
  { from: "/docs/Features/Trackable", to: "/docs/features/trackable" },
  { from: "/docs/Views", to: "/docs/views" },
];
