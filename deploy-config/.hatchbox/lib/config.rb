# frozen_string_literal: true

module Hatchbox
  module Config
    CM_DEPLOYMENT_SLACK_WEBHOOK_URL = 'https://hooks.slack.com/services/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'

    def self.app_name
      ENV.fetch('PROJECT_NAME') { CmAdmin.config.project_name.presence || 'N/A' }
    end

    def self.env_name
      ENV.fetch('RAILS_ENV', 'N/A').capitalize
    end

    def self.hatchbox_logs_url
      "https://app.hatchbox.io/apps/#{ENV.fetch('HATCHBOX_APP_ID', '')}/logs/#{ENV.fetch('LOG_ID', '')}"
    end

    def self.app_url
      ENV.fetch('APP_URL', Rails.application.credentials.dig(:be_url).to_s)
    end

    def self.slack_webhook
      ENV.fetch('SLACK_WEBHOOK_URL', CM_DEPLOYMENT_SLACK_WEBHOOK_URL)
    end

    def self.deployment_alerts?
      !CmAdmin.config.respond_to?(:deployment_alerts) || CmAdmin.config.deployment_alerts
    end
  end
end
