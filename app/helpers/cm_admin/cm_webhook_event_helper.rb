module CmAdmin
  module CmWebhookEventHelper
    def cm_webhook_event_service_options
      cm_services = ::CmWebhookEvent.cm_services.keys.map { |k| [k.to_s.titleize, k.to_s] }
      host_services = if ::CmWebhookEvent.defined_enums.key?('host_service')
                        ::CmWebhookEvent.host_services.keys.map { |k| [k.to_s.titleize, k.to_s] }
                      else
                        []
                      end
      cm_services + host_services
    end

    def cm_webhook_event_type_options
      ::CmWebhookEvent.distinct.pluck(:event_type).compact.map { |t| [t, t] }
    end

    def format_webhook_payload(record, _field_name)
      return '{}' if record.payload.blank?

      JSON.pretty_generate(record.payload)
    rescue StandardError
      record.payload.to_s
    end

    def format_eventable(record, _field_name)
      eventable = record.eventable
      return '-' if eventable.nil?

      eventable = eventable.eventable if eventable.respond_to?(:eventable) && eventable.eventable.present?

      linkable = find_linkable_record(eventable)
      return "#{eventable.class.name.titleize} - #{eventable.id}" if linkable.nil?

      display_text = display_name(linkable)
      model_name = linkable.class.name.underscore
      path = "cm_show_#{model_name}_path"

      link_to display_text, cm_admin.send(path, linkable.id), data: { turbo_frame: "_top" }
    rescue NoMethodError, NameError => e
      Airbrake.notify(e, context: { message: 'CmWebhookEventHelper#format_eventable failed' }) if defined?(Airbrake)
      record.eventable_type&.presence || '-'
    end

    def format_event_recipient(record, _field_name)
      recipient = record.recipient
      if recipient.nil?
        return record.payload['Recipient'].presence || record.payload['Email'].presence || '—'
      end

      email = recipient.try(:email).presence || '—'
      linkable = find_linkable_record(recipient)
      return email if linkable.nil?

      link_to(email, cm_admin.send("cm_show_#{linkable.class.name.underscore}_path", linkable.id),
              data: { turbo_frame: '_top' })
    rescue NoMethodError, NameError => e
      Airbrake.notify(e, context: { message: 'CmWebhookEventHelper#format_event_recipient failed' }) if defined?(Airbrake)
      email
    end

    def format_event_error_message(record, _field_name)
      record.error_message.presence || '—'
    end

    def find_linkable_record(record)
      current = record
      visited = Set.new
      while current.present? && !visited.include?(current.class.name)
        visited << current.class.name
        model_name = current.class.name.underscore
        return current if cm_admin.respond_to?("cm_show_#{model_name}_path")

        break
      end
      nil
    end
  end
end
