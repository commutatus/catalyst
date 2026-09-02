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

EVENT_TYPES = {
  "pre_build" => {
    title: "Deployment Started",
    emoji: "hourglass_flowing_sand",
    message: ->(app_name, env_name) { "#{app_name} has started to deploy via Hatchbox.\n:package: Environment: #{env_name}" },
    button_text: "View on Hatchbox",
    button_url: ->(hatchbox_url) { hatchbox_url },
    button_style: nil
  },
  "post_deploy" => {
    title: "Deployment Complete",
    emoji: "done",
    message: ->(app_name, env_name) { "#{app_name} has been deployed successfully via Hatchbox.\n:package: Environment: #{env_name}" },
    button_text: "View on Hatchbox",
    button_url: ->(hatchbox_url) { hatchbox_url },
    button_style: nil
  },
  "failed_deploy" => {
    title: "Deployment Failed",
    emoji: "x",
    message: ->(app_name, env_name) { "#{app_name} deployment failed via Hatchbox.\n:package: Environment: #{env_name}" },
    button_text: "View Hatchbox Log",
    button_url: lambda { |_|
      ENV.fetch("HATCHBOX_LOGS_URL", nil) || "https://app.hatchbox.io/apps/#{ENV.fetch('HATCHBOX_APP_ID', '')}/logs/#{ENV.fetch('LOG_ID', '')}"
    },
    button_style: "danger"
  }
}.freeze

def app_name_base
  dir = ENV.fetch("DIR", ".")
  basename = File.basename(dir)
  basename.tr("-", " ").split.map(&:capitalize).join(" ")
end

def env_name
  env = ENV.fetch("RAILS_ENV", "production")
  env.capitalize
end

def hatchbox_url
  app_id = ENV.fetch("HATCHBOX_APP_ID", "")
  "https://app.hatchbox.io/apps/#{app_id}/"
end

def app_url
  ENV.fetch("APP_URL", "")
end

def slack_webhook
  ENV.fetch("SLACK_WEBHOOK", "")
end

def build_buttons(event_config, hatchbox_url_value, app_url_value)
  buttons = []

  button_url = event_config[:button_url].call(hatchbox_url_value)
  button = {
    type: "button",
    text: { type: "plain_text", text: event_config[:button_text] },
    url: button_url
  }
  button[:style] = event_config[:button_style] if event_config[:button_style]
  buttons << button

  if app_url_value && !app_url_value.empty?
    buttons << {
      type: "button",
      text: { type: "plain_text", text: "View Application" },
      url: app_url_value,
      style: "primary"
    }
  end

  buttons
end

def build_payload(event_config, app_name_value, env_name_value, hatchbox_url_value, app_url_value)
  message = event_config[:message].call(app_name_value, env_name_value)
  buttons = build_buttons(event_config, hatchbox_url_value, app_url_value)

  {
    blocks: [
      { type: "header", text: { type: "plain_text", text: event_config[:title], emoji: true } },
      { type: "section", text: { type: "mrkdwn", text: ":#{event_config[:emoji]}: #{message}" } },
      { type: "divider" },
      { type: "actions", elements: buttons }
    ]
  }
end

def send_slack(payload)
  webhook = slack_webhook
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

event_type = ARGV[0]

unless EVENT_TYPES.key?(event_type)
  warn "Usage: ruby hatchbox_notification.rb <event_type>"
  warn "Event types: #{EVENT_TYPES.keys.join(', ')}"
  exit 1
end

event_config = EVENT_TYPES[event_type]
app_name_value = app_name_base
env_name_value = env_name
hatchbox_url_value = hatchbox_url
app_url_value = app_url

payload = build_payload(event_config, app_name_value, env_name_value, hatchbox_url_value, app_url_value)
send_slack(payload)
