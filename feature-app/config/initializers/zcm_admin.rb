Rails.application.reloader.to_prepare do
  CmAdmin.configure do |config|
    # Sets the default layout to be used for admin
    config.layout = 'admin'
    config.included_models = [Constant, User, CmRole, DemoForm, CmPlatformSetting, CmSupportTicket, CmCronJob, CmCronJobLog, ApiToken, CmPrompt,
                              CtFileExport, CtFileImport]
    config.project_name = Rails.configuration.x.project_settings.name
    config.auth_method = :otp
    config.use_catalyst_otp = true
    config.mcp_enabled = true
    config.mcp_system_prompt = <<~PROMPT
      You are reading records from the cm-admin feature test platform via MCP tools.

      Project structure:
      - User — platform users. `cm_role_id` references the user's current role.
      - CmRole — roles that gate permissions across the admin UI and MCP tools.
      - CmSupportTicket — support requests raised by users.
      - CmCronJob / CmCronJobLog — scheduled jobs and their execution logs.
        Aggregations on CmCronJobLog should be grouped by `cm_cron_job_id`.
      - ApiToken — personal access tokens (PATs) used to authenticate MCP calls.
      - CmPlatformSetting — global platform configuration; usually a single row.
      - CmPrompt — prompt templates. The `content` field may be large; request
        only the fields you need when listing.
      - DemoForm / Constant — demo/test models, not production data.

      Best practices:
      - Use aggregate tools for counts/sums/averages instead of listing all rows.
      - Use `fetch_options` to resolve select filter values before filtering.
      - When unsure about a field's meaning, prefer `list_models` and the tool
        schemas over assumptions.
    PROMPT
  end
end
