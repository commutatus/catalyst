# frozen_string_literal: true

# Hatchbox deployment notification script
# Sends Slack notifications for deployment lifecycle events.
# Runs inside `bin/rails runner` so Rails config/credentials are available.
#
# Usage: HATCHBOX_EVENT_TYPE=<event_type> bin/rails runner hatchbox_notification.rb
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

      unless EventTypes::EVENTS.key?(event_type)
        warn "Usage: HATCHBOX_EVENT_TYPE=<event_type> bin/rails runner hatchbox_notification.rb"
        warn "Event types: #{EventTypes::EVENTS.keys.join(', ')}"
        exit 1
      end

      payload = EventTypes.build_payload(event_type)
      EventTypes.send_notification(payload)
    end
  end
end

Hatchbox::Notification.run(ENV.fetch('HATCHBOX_EVENT_TYPE', ''))
