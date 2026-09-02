# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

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
