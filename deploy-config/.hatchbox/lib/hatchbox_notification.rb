# frozen_string_literal: true

# Hatchbox deployment notification script
# Sends Slack notifications for deployment lifecycle events.
#
# Usage: HATCHBOX_EVENT_TYPE=<event_type> ruby hatchbox_notification.rb
# event_type: "pre_build", "post_deploy", or "failed_deploy"

require_relative "config"
require_relative "event_types"

module Hatchbox
  module Notification
    def self.run(event_type)
      unless Config.deployment_alerts?
        puts "deployment_alerts is disabled — skipping Hatchbox deployment notification."
        return
      end

      missing_values = Config.missing_config_values
      unless missing_values.empty?
        warn "Deployment notification config not available: #{missing_values.join(', ')}"
        EventTypes.send_notification(EventTypes.build_config_unavailable_payload(missing_values))
        exit 0
      end

      unless EventTypes::EVENTS.key?(event_type)
        warn "Usage: HATCHBOX_EVENT_TYPE=<event_type> ruby hatchbox_notification.rb"
        warn "Event types: #{EventTypes::EVENTS.keys.join(', ')}"
        exit 1
      end

      payload = EventTypes.build_payload(event_type)
      EventTypes.send_notification(payload)
    end
  end
end

Hatchbox::Notification.run(ENV.fetch('HATCHBOX_EVENT_TYPE', ''))
