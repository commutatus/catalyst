# frozen_string_literal: true

require 'json'
require 'net/http'
require 'uri'

module Hatchbox
  module EventTypes
    EVENTS = {
      'pre_build' => {
        title: 'Deployment Started',
        emoji: 'hourglass_flowing_sand',
        message: lambda { |app_name, env_name|
          "*#{app_name}* has started to deploy via Hatchbox.\n:package: Environment: *#{env_name}*"
        },
        button_text: 'View Hatchbox Log',
        button_style: nil
      },
      'post_deploy' => {
        title: 'Deployment Complete',
        emoji: 'done',
        message: lambda { |app_name, env_name|
          "*#{app_name}* has been deployed successfully via Hatchbox.\n:package: Environment: *#{env_name}*"
        },
        button_text: 'View Hatchbox Log',
        button_style: nil
      },
      'failed_deploy' => {
        title: 'Deployment Failed',
        emoji: 'x',
        message: lambda { |app_name, env_name|
          "*#{app_name}* deployment failed via Hatchbox.\n:package: Environment: *#{env_name}*"
        },
        button_text: 'View Hatchbox Log',
        button_style: 'danger'
      }
    }.freeze

    def self.build_payload(event_type)
      event = EVENTS[event_type]
      return nil unless event

      app_name = Config.app_name
      env_name = Config.env_name

      message = event[:message].call(app_name, env_name)
      buttons = build_buttons(event)

      {
        blocks: [
          { type: 'header', text: { type: 'plain_text', text: event[:title], emoji: true } },
          { type: 'section', text: { type: 'mrkdwn', text: ":#{event[:emoji]}: #{message}" } },
          { type: 'divider' },
          { type: 'actions', elements: buttons }
        ]
      }
    end

    def self.build_config_unavailable_payload(missing_values)
      missing_list = missing_values.map { |name| "• `#{name}`" }.join("\n")

      text = ":warning: Deployment notification config for *#{Config.hatchbox_app_name}* is not available. " \
             "These values need to be updated for this environment:\n#{missing_list}\n"
      text += ":package: Environment: *#{Config.env_name}*\n"
      text += ":desktop_computer: Server: *#{Config.server_name}*\n"
      text += 'Set them under Environment Variables in the Hatchbox dashboard.'

      {
        blocks: [
          { type: 'header', text: { type: 'plain_text', text: 'Deployment Notification Config Not Available', emoji: true } },
          { type: 'section', text: { type: 'mrkdwn', text: text } },
          { type: 'actions', elements: [
            {
              type: 'button',
              text: { type: 'plain_text', text: 'Environment Variables' },
              url: Config.hatchbox_env_vars_url,
              style: 'primary'
            }
          ] }
        ]
      }
    end

    def self.build_buttons(event)
      buttons = []

      button = {
        type: 'button',
        text: { type: 'plain_text', text: event[:button_text] },
        url: Config.hatchbox_logs_url
      }
      button[:style] = event[:button_style] if event[:button_style]
      buttons << button

      app_url = Config.app_url
      if app_url && !app_url.empty?
        buttons << {
          type: 'button',
          text: { type: 'plain_text', text: 'View Application' },
          url: app_url,
          style: 'primary'
        }
      end

      buttons
    end

    def self.send_notification(payload)
      return false unless payload

      webhook = Config.slack_webhook
      if webhook.empty?
        warn 'Error: SLACK_WEBHOOK_URL is not set'
        return false
      end

      uri = URI.parse(webhook)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true if uri.scheme == 'https'
      http.open_timeout = 5
      http.read_timeout = 10

      request = Net::HTTP::Post.new(uri.path, 'Content-Type' => 'application/json')
      request.body = JSON.generate(payload)

      response = http.request(request)

      if response.code.to_i.between?(200, 299)
        true
      else
        false
      end
    rescue StandardError
      false
    end
  end
end
