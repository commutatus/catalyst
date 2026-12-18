module Catalyst
  module FilterOptionsHelper
    def ct_boolean_filter_options(_ = nil, _ = nil)
      [["Yes", true], ["No", false]]
    end

    def ct_cron_job_options(cron_job = nil, _ = nil)
      current = cron_job&.registered_job
      ::Catalyst.config.cron_jobs.keys.sort.map { |key| [key, (key == current&.key) ? cron_job.command : key] }
    end

    def ct_cron_job_log_status_options(_ = nil, _ = nil)
      ::Catalyst::CronJobLog.statuses.keys.map { |status| [status.titleize, status] }
    end

    def ct_file_export_model_options(_ = nil, _ = nil)
      ::Catalyst.config.catalyst_models.map { |model| [model.name.titleize, model.name] }
    end

    def ct_file_import_status_options(_ = nil, _ = nil)
      ::Catalyst::FileImport.statuses.keys.map { |status| [status.titleize, status] }
    end

    def ct_platform_setting_value_options(record = nil, _ = nil)
      setting = ::Catalyst::PlatformSetting::DEFAULT_SETTINGS.find { |s| s[:name] == record&.name }
      setting&.dig(:collection) || []
    end
  end
end
