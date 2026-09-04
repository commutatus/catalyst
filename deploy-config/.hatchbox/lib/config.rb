# frozen_string_literal: true

module Hatchbox
  module Config
    CM_DEPLOYMENT_SLACK_WEBHOOK_URL = 'https://hooks.slack.com/services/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'

    def self.app_name
      ENV.fetch('PROJECT_NAME', 'N/A')
    end

    def self.env_name
      ENV.fetch('RAILS_ENV', 'N/A').capitalize
    end

    def self.hatchbox_logs_url
      "https://app.hatchbox.io/apps/#{ENV.fetch('HATCHBOX_APP_ID', '')}/logs/#{ENV.fetch('LOG_ID', '')}"
    end

    def self.app_url
      ENV.fetch('APP_URL', '')
    end

    def self.slack_webhook
      ENV.fetch('SLACK_WEBHOOK_URL', CM_DEPLOYMENT_SLACK_WEBHOOK_URL)
    end
  end
end
