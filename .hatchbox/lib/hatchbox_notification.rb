#!/usr/bin/env ruby
# frozen_string_literal: true

# Hatchbox deployment notification script
# Sends Slack notifications for deployment lifecycle events.
#
# Usage: ruby hatchbox_notification.rb <event_type>
# event_type: "pre_build", "post_deploy", or "failed_deploy"

require "json"
require "net/http"
require "uri"

require_relative "config"
require_relative "event_types"

module Hatchbox
  module SlackSender
    def self.send_notification(payload)
      webhook = Config.slack_webhook
      if webhook.empty?
        warn "Error: SLACK_WEBHOOK is not set"
        return false
      end

      uri = URI.parse(webhook)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true if uri.scheme == "https"

      request = Net::HTTP::Post.new(uri.path, "Content-Type" => "application/json")
      request.body = JSON.generate(payload)

      response = http.request(request)

      if response.code.to_i.between?(200, 299)
        warn "Slack response: #{response.body}" if response.body && !response.body.empty? && response.body != "ok"
        true
      else
        warn "Error: Slack notification failed (HTTP #{response.code})"
        warn "Response: #{response.body}"
        false
      end
    rescue StandardError => e
      warn "Error: Slack notification failed (#{e.message})"
      false
    end
  end
end

event_type = ARGV[0]

unless Hatchbox::EventTypes::EVENTS.key?(event_type)
  warn "Usage: ruby hatchbox_notification.rb <event_type>"
  warn "Event types: #{Hatchbox::EventTypes::EVENTS.keys.join(', ')}"
  exit 1
end

payload = Hatchbox::EventTypes.build_payload(event_type)
Hatchbox::SlackSender.send_notification(payload)
