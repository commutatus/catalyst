#!/usr/bin/env ruby
# frozen_string_literal: true

# Hatchbox deployment notification script
# Sends Slack notifications for deployment lifecycle events.
#
# Usage: ruby hatchbox_notification.rb <event_type>
# event_type: "pre_build", "post_deploy", or "failed_deploy"

require_relative "config"
require_relative "slack_sender"
require_relative "event_types"

event_type = ARGV[0]

unless Hatchbox::EventTypes::EVENTS.key?(event_type)
  warn "Usage: ruby hatchbox_notification.rb <event_type>"
  warn "Event types: #{Hatchbox::EventTypes::EVENTS.keys.join(', ')}"
  exit 1
end

payload = Hatchbox::EventTypes.build_payload(event_type)
Hatchbox::SlackSender.send_notification(payload)
