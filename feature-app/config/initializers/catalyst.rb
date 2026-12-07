Catalyst.configure do |config|
  # Sets the default layout to be used for admin
  config.layout = "admin"
  config.included_models = [Constant, User, Catalyst::Role, DemoForm, LeaveRequest, LeaveType, Holiday,
    EmployeeLeaveBalance, CompensatoryLeaveCredit, BlogPost, BlogCategory, Catalyst::PlatformSetting, Catalyst::SupportTicket, Catalyst::CronJob,
    Catalyst::CronJobLog, Catalyst::ApiToken, Catalyst::Prompt, Catalyst::FileExport, Catalyst::FileImport, Job, JobApplication, Billing::Invoice, Billing::LineItem,
    Catalyst::Workflow, Catalyst::WorkflowRun, Catalyst::WorkflowVersion]
  config.project_name = Rails.configuration.x.project_settings.name
  config.auth_method = :otp
  config.mcp_enabled = true
  config.hotwire_native_enabled = true
  config.mcp_oauth_enabled = true
  config.count_threshold = Rails.env.test? ? nil : 5
  config.mcp_system_prompt = <<~PROMPT
    You are reading records from the Catalyst feature test platform via MCP tools.

    Project structure:
    - User — platform users. `ct_role_id` references the user's current role;
      users with the Employee role own leave requests, balances, and credits.
    - Catalyst::Role — roles that gate permissions across the admin UI and MCP tools.
    - Catalyst::SupportTicket — support requests raised by users.
    - Catalyst::CronJob / Catalyst::CronJobLog — scheduled jobs and their execution logs.
      Aggregations on Catalyst::CronJobLog should be grouped by `ct_cron_job_id`.
    - ApiToken — personal access tokens (PATs) used to authenticate MCP calls.
    - Catalyst::PlatformSetting — global platform configuration; usually a single row.
    - Catalyst::Prompt — prompt templates. The `content` field may be large; request
      only the fields you need when listing.
    - LeaveRequest, LeaveType, EmployeeLeaveBalance, and CompensatoryLeaveCredit —
      leave-management records used to exercise admin workflows.
    - BlogPost / BlogCategory — blog records with draft/published/archived
      lifecycle actions used to exercise custom actions and filters.
    - Holiday — holiday dates excluded from leave duration calculations.
    - Catalyst::Workflow — scheduled reports that run as their owner. To create one, call
      workflow_options, then workflow_preview, then the workflow create tool.
    - Job / JobApplication — job listings with questions, and applications
      submitted by users with an answer to each job question.
    - DemoForm / Constant — demo/test models, not production data.

    Best practices:
    - Use aggregate tools for counts/sums/averages instead of listing all rows.
    - Use `fetch_options` to resolve select filter values before filtering.
    - When unsure about a field's meaning, prefer `list_models` and the tool
      schemas over assumptions.
  PROMPT
end
