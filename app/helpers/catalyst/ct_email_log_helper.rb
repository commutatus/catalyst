module Catalyst
  module CtEmailLogHelper
    def ct_email_log_module_options
      Catalyst.config.included_models.map { |model| [model.name.titleize, model.name] }
    end

    def ct_email_purpose_options
      Catalyst::EmailUnsubscription::PURPOSE_LABELS.map { |email_purpose, label| [label, email_purpose] }
    end

    def ct_email_log_purpose_options
      ::Catalyst::EmailLog.distinct.pluck(:email_purpose).sort.map { |email_purpose| [email_purpose, email_purpose] }
    end

    def ct_email_log_sender_options
      ::Catalyst::EmailLog.distinct.pluck(:from_email).compact.map { |email| [email, email] }
    end

    def ct_email_log_recipient_options
      ::Catalyst::EmailLog.pluck(:to).flat_map do |t|
        recipients = parse_recipients(t)
        recipients.map { |r| r.is_a?(Hash) ? r["email"] : r }
      end.compact.uniq.map { |email| [email, email] }
    end

    def parse_recipients(t)
      return Array(t) unless t.is_a?(String)

      JSON.parse(t.presence || "[]")
    rescue JSON::ParserError
      [t]
    end

    def ct_email_log_record_link_text(record, _field_name)
      return record.record_id.to_s unless record.record&.respond_to?(:formatted_id)

      record.record.formatted_id.to_s.presence || record.record_id.to_s
    end

    def ct_email_log_module_name_display(record, _field_name)
      record.module_name.presence || "-"
    end

    def ct_email_log_record_display(record, field_name)
      return "-" if record.record_url.blank?

      link_to ct_email_log_record_link_text(record, field_name), record.record_url, target: "_blank", data: {turbo_frame: "_top"}
    end

    def format_recipient_date(recipient, field_name)
      value = recipient.send(field_name)
      return "—" if value.blank?

      parsed = value.is_a?(String) ? Time.zone.parse(value) : value
      local_time(parsed, "%I:%M:%S %p, %d %b, %Y")
    rescue ArgumentError, TypeError
      "—"
    end
  end
end
