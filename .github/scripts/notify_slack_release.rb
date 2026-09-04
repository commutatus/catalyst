#!/usr/bin/env ruby
# frozen_string_literal: true

# Sends a rich Slack notification for a cm-admin release.
# Usage: ruby notify_slack_release.rb <version> <repository> <webhook_url> <summary> <highlights> [docs_url] [warning] [migration_commands]
#
# <summary>             — 1-2 sentence AI-generated summary
# <highlights>          — newline-separated bullet points
# [docs_url]            — optional URL to the changelog docs page
# [warning]             — optional warning text for breaking changes or migrations
# [migration_commands]  — optional newline-separated rake/migration commands to run

require 'net/http'
require 'uri'
require 'json'

def escape_md(text)
  text.to_s.gsub('\\', '\\\\\\\\')
end

version = ARGV[0]
repository = ARGV[1]
webhook_url = ARGV[2]
summary = ARGV[3] || ''
highlights = ARGV[4] || ''
docs_url = ARGV[5] || ''
warning = ARGV[6] || ''
migration_commands = ARGV[7] || ''

if !version || !repository || !webhook_url
  warn 'Usage: ruby notify_slack_release.rb <version> <repository> <webhook_url> <summary> <highlights> [docs_url] [warning] [migration_commands]'
  exit 1
end

release_url = "https://github.com/#{repository}/releases/tag/#{version}"
current_date = Time.now.strftime('%Y-%m-%d')

highlight_bullets = highlights.to_s.lines.map(&:strip).reject(&:empty?).map { |l| "• #{l}" }
highlights_text = escape_md(highlight_bullets.join("\n"))
summary_text = escape_md(summary)

buttons = [
  {
    type: 'button',
    text: { type: 'plain_text', text: '🔖 View Release', emoji: true },
    style: 'primary',
    url: release_url
  }
]

if docs_url.to_s.strip.size.positive?
  buttons << {
    type: 'button',
    text: { type: 'plain_text', text: '📖 Changelog Docs', emoji: true },
    url: docs_url
  }
end

payload = {
  blocks: [
    {
      type: 'header',
      text: { type: 'plain_text', text: "🚀 Catalyst #{version} released", emoji: true }
    }
  ]
}

if warning.to_s.strip.size.positive?
  warning_text = escape_md("⚠️ *WARNING:* #{warning}")
  payload[:blocks] << {
    type: 'section',
    text: { type: 'mrkdwn', text: warning_text }
  }
end

if migration_commands.to_s.strip.size.positive?
  cmd_lines = migration_commands.to_s.lines.map(&:strip).reject(&:empty?).map { |cmd| "`#{cmd}`" }
  migration_text = "🔄 *Migration Required — run the following:*
#{cmd_lines.join("\n")}"
  payload[:blocks] << {
    type: 'section',
    text: { type: 'mrkdwn', text: escape_md(migration_text) }
  }
  payload[:blocks] << { type: 'divider' }
end

payload[:blocks].concat([
                          {
                            type: 'section',
                            text: { type: 'mrkdwn', text: summary_text }
                          },
                          { type: 'divider' },
                          {
                            type: 'section',
                            text: { type: 'mrkdwn', text: highlights_text }
                          },
                          {
                            type: 'actions',
                            elements: buttons
                          },
                          {
                            type: 'context',
                            elements: [
                              { type: 'mrkdwn', text: "Released on *#{current_date}* | Maintained by *Commutatus Team*" }
                            ]
                          }
                        ])

uri = URI(webhook_url)
http = Net::HTTP.new(uri.host, uri.port)
http.use_ssl = true
request = Net::HTTP::Post.new(uri)
request['Content-Type'] = 'application/json'
request.body = JSON.generate(payload)

response = http.request(request)

if response.is_a?(Net::HTTPSuccess)
  puts '✅ Slack notification sent successfully!'
else
  warn "❌ Failed to send Slack notification: #{response.code} #{response.message}"
  exit 1
end
