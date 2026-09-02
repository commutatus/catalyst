# frozen_string_literal: true

module Hatchbox
  module EventTypes
    EVENTS = {
      "pre_build" => {
        title: "Deployment Started",
        emoji: "hourglass_flowing_sand",
        message: ->(app_name, env_name) { "#{app_name} has started to deploy via Hatchbox.\n:package: Environment: #{env_name}" },
        button_text: "View on Hatchbox",
        button_url: ->(url) { url },
        button_style: nil
      },
      "post_deploy" => {
        title: "Deployment Complete",
        emoji: "done",
        message: ->(app_name, env_name) { "#{app_name} has been deployed successfully via Hatchbox.\n:package: Environment: #{env_name}" },
        button_text: "View on Hatchbox",
        button_url: ->(url) { url },
        button_style: nil
      },
      "failed_deploy" => {
        title: "Deployment Failed",
        emoji: "x",
        message: ->(app_name, env_name) { "#{app_name} deployment failed via Hatchbox.\n:package: Environment: #{env_name}" },
        button_text: "View Hatchbox Log",
        button_url: ->(_) { Config.hatchbox_logs_url },
        button_style: "danger"
      }
    }.freeze

    def self.build_payload(event_type)
      event = EVENTS[event_type]
      return nil unless event

      app_name = Config.app_name
      env_name = Config.env_name
      hatchbox_url = Config.hatchbox_url
      app_url = Config.app_url

      message = event[:message].call(app_name, env_name)
      buttons = build_buttons(event, hatchbox_url, app_url)

      {
        blocks: [
          { type: "header", text: { type: "plain_text", text: event[:title], emoji: true } },
          { type: "section", text: { type: "mrkdwn", text: ":#{event[:emoji]}: #{message}" } },
          { type: "divider" },
          { type: "actions", elements: buttons }
        ]
      }
    end

    def self.build_buttons(event, hatchbox_url, app_url)
      buttons = []

      button = {
        type: "button",
        text: { type: "plain_text", text: event[:button_text] },
        url: event[:button_url].call(hatchbox_url)
      }
      button[:style] = event[:button_style] if event[:button_style]
      buttons << button

      if app_url && !app_url.empty?
        buttons << {
          type: "button",
          text: { type: "plain_text", text: "View Application" },
          url: app_url,
          style: "primary"
        }
      end

      buttons
    end
  end
end
