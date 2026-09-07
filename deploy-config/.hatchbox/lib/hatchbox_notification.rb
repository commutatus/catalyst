# frozen_string_literal: true

# Hatchbox deployment notification script
# Sends Slack notifications for deployment lifecycle events.
# Runs inside `bin/rails runner` so Rails config/credentials are available.
#
# Usage: HATCHBOX_EVENT_TYPE=<event_type> bin/rails runner hatchbox_notification.rb
# event_type: "pre_build", "post_deploy", or "failed_deploy"

require_relative "config"
require_relative "event_types"

unless Hatchbox::Config.deployment_alerts?
  puts "deployment_alerts is disabled — skipping Hatchbox deployment notification."
  exit 0
end

event_type = ENV.fetch('HATCHBOX_EVENT_TYPE', '')

unless Hatchbox::EventTypes::EVENTS.key?(event_type)
  warn "Usage: HATCHBOX_EVENT_TYPE=<event_type> bin/rails runner hatchbox_notification.rb"
  warn "Event types: #{Hatchbox::EventTypes::EVENTS.keys.join(', ')}"
  exit 1
end

payload = Hatchbox::EventTypes.build_payload(event_type)
Hatchbox::EventTypes.send_notification(payload)
