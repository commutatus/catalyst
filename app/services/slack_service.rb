# frozen_string_literal: true

class SlackService
  class << self
    def send_notification(webhook_url, payload)
      return unless webhook_url.present?

      uri = URI.parse(webhook_url)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true

      request = Net::HTTP::Post.new(uri.request_uri)
      request['Content-Type'] = 'application/json'
      request.body = payload.to_json

      response = http.request(request)

      Rails.logger.error "Slack notification failed with status #{response.code}: #{response.body}" unless response.code == '200'
      Rails.logger.info "Slack notification response: #{response.code} - #{response.body}" if response.code == '200'

      response
    rescue StandardError => e
      Rails.logger.error "Failed to send Slack notification: #{e.message}"
      nil
    end
  end
end
