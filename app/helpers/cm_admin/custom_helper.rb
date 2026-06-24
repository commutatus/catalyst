module CmAdmin
  module CustomHelper
    def cm_email_log_module_options
      CmAdmin.config.included_models.map { |model| [model.name.titleize, model.name] }
    end

    def cm_email_log_sender_options
      ::CmEmailLog.distinct.pluck(:from_email).compact.map { |email| [email, email] }
    end

    def cm_email_log_recipient_options
      ::CmEmailLog.pluck(:to).flat_map do |t|
        recipients = t.is_a?(String) ? JSON.parse(t || '[]') : Array(t)
        recipients.map { |r| r.is_a?(Hash) ? r['email'] : r }
      end.compact.uniq.map { |email| [email, email] }
    end
  end
end
