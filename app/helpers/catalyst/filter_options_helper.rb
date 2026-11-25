module Catalyst
  module FilterOptionsHelper
    def cm_boolean_filter_options(_ = nil, _ = nil)
      [["Yes", true], ["No", false]]
    end

    def cm_cron_job_log_status_options(_ = nil, _ = nil)
      ::Catalyst::CronJobLog.statuses.keys.map { |status| [status.titleize, status] }
    end

    def ct_file_export_model_options(_ = nil, _ = nil)
      ::Catalyst.config.cm_admin_models.map { |model| [model.name.titleize, model.name] }
    end

    def ct_file_import_status_options(_ = nil, _ = nil)
      ::Catalyst::FileImport.statuses.keys.map { |status| [status.titleize, status] }
    end
  end
end
