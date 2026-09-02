# frozen_string_literal: true

module Hatchbox
  module Config
    def self.app_name
      ENV.fetch("PROJECT_NAME", nil) || default_app_name
    end

    def self.default_app_name
      dir = ENV.fetch("DIR", ".")
      basename = File.basename(dir)
      basename.tr("-", " ").split.map(&:capitalize).join(" ")
    end

    def self.env_name
      ENV.fetch("RAILS_ENV", "production").capitalize
    end

    def self.hatchbox_url
      app_id = ENV.fetch("HATCHBOX_APP_ID", "")
      "https://app.hatchbox.io/apps/#{app_id}/"
    end

    def self.hatchbox_logs_url
      ENV.fetch("HATCHBOX_LOGS_URL", nil) ||
        "https://app.hatchbox.io/apps/#{ENV.fetch('HATCHBOX_APP_ID', '')}/logs/#{ENV.fetch('LOG_ID', '')}"
    end

    def self.app_url
      ENV.fetch("APP_URL", "")
    end

    def self.slack_webhook
      "https://hooks.slack.com/services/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"
    end
  end
end
