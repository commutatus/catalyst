# frozen_string_literal: true

class SlackService
  WEBHOOK_URL = %r{\Ahttps://hooks\.slack\.com/services/[A-Z0-9]+/[A-Z0-9]+/[A-Za-z0-9]+\z}

  class << self
    def webhook_url?(url)
      url.to_s.match?(WEBHOOK_URL)
    end

    def send_notification(webhook_url, payload)
      return if webhook_url.blank?

      unless webhook_url?(webhook_url)
        Rails.logger.error "Slack notification not sent: the URL is not a Slack incoming webhook"
        return
      end

      uri = URI.parse(webhook_url)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true

      request = Net::HTTP::Post.new(uri.request_uri)
      request["Content-Type"] = "application/json"
      request.body = payload.to_json

      response = http.request(request)

      Rails.logger.error "Slack notification failed with status #{response.code}" unless response.code == "200"

      response
    rescue => e
      Rails.logger.error "Failed to send Slack notification: #{e.message}"
      nil
    end
  end
end
