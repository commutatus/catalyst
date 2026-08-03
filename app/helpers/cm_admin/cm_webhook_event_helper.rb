module CmAdmin
  module CmWebhookEventHelper
    def cm_webhook_event_service_options
      cm_services = ::CmWebhookEvent.cm_services.keys.map { |k| [k.to_s.titleize, k] }
      host_services = if ::CmWebhookEvent.respond_to?(:host_services)
                         ::CmWebhookEvent.host_services.keys.map { |k| [k.to_s.titleize, k] }
                       else
                         []
                       end
      cm_services + host_services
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

      model_name = eventable.class.name.underscore
      display_text = display_name(eventable)

      begin
        link_to display_text, cm_admin.send("cm_show_#{model_name}_path", eventable.id)
      rescue StandardError
        display_text
      end
    end
  end
end
