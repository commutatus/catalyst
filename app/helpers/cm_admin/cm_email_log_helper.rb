module CmAdmin
  module CmEmailLogHelper
    def cm_email_log_module_options
      CmAdmin.config.included_models.map { |model| [model.name.titleize, model.name] }
    end

    def cm_email_log_sender_options
      ::CmEmailLog.distinct.pluck(:from_email).compact.map { |email| [email, email] }
    end

    def cm_email_log_recipient_options
      recipient_values = ::CmEmailLog.pluck(:to).flat_map do |value|
        parsed_recipients = parse_recipients(value)
        parsed_recipients.map { |recipient| recipient.is_a?(Hash) ? recipient['email'] : recipient }
      end

      recipient_values.compact.uniq.map { |email| [email, email] }
    end

    def parse_recipients(recipients)
      return Array(recipients) unless recipients.is_a?(String)

      JSON.parse(recipients.presence || '[]')
    rescue JSON::ParserError
      [recipients]
    end

    def cm_email_log_record_link_text(record, _field_name)
      return record.record_id.to_s unless record.record.respond_to?(:formatted_id)

      record.record.formatted_id.to_s.presence || record.record_id.to_s
    end

    def cm_email_log_module_name_display(record, _field_name)
      record.module_name.presence || '-'
    end

    def cm_email_log_record_display(record, field_name)
      return '-' if record.record_url.blank?

      link_to cm_email_log_record_link_text(record, field_name), record.record_url, target: '_blank', data: { turbo_frame: '_top' }
    end

    def format_recipient_date(recipient, field_name)
      value = recipient.send(field_name)
      return '—' if value.blank?

      parsed = value.is_a?(String) ? Time.zone.parse(value) : value
      local_time(parsed, '%I:%M:%S %p, %d %b, %Y')
    rescue ArgumentError, TypeError
      '—'
    end
  end
end
