module CmAdmin
  module CmWebhookLogHelper
    def cm_webhook_log_source_options
      ::CmWebhookLog.distinct.pluck(:source).compact.map { |source| [source.titleize, source] }
    end

    def format_webhook_payload(record, _field_name)
      return '{}' if record.payload.blank?

      JSON.pretty_generate(record.payload)
    rescue StandardError
      record.payload.to_s
    end
  end
end
