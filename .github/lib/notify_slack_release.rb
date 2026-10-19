#!/usr/bin/env ruby
# frozen_string_literal: true

# Sends a rich Slack notification for a Catalyst release.
# Usage: ruby notify_slack_release.rb <version> <repository> <webhook_url> <highlights> <details> [docs_url] [warning] [migration_commands]
#
# <highlights>          — newline-separated AI-generated highlight bullets
# <details>             — newline-separated detail bullets (with PR links)
# [docs_url]            — optional URL to the changelog docs page
# [warning]             — optional warning text for breaking changes or migrations
# [migration_commands]  — optional newline-separated rake/migration commands to run

require 'net/http'
require 'uri'
require 'json'

def escape_md(text)
  text.to_s.gsub('\\', '\\\\\\\\')
end

def bulletize(text)
  text.to_s.lines.map(&:strip).reject(&:empty?)
      .map { |l| l.sub(/\A[•\-*‣·▪◦]\s*/, '') }
      .map { |l| "• #{l}" }.join("\n")
end

def ordinal_day(day)
  suffix = if [11, 12, 13].include?(day % 100)
             'th'
           else
             case day % 10
             when 1 then 'st'
             when 2 then 'nd'
             when 3 then 'rd'
             else 'th'
             end
           end
  "#{day}#{suffix}"
end

version = ARGV[0]
repository = ARGV[1]
webhook_url = ARGV[2]
highlights = ARGV[3] || ''
details = ARGV[4] || ''
docs_url = ARGV[5] || ''
warning = ARGV[6] || ''
migration_commands = ARGV[7] || ''

if !version || !repository || !webhook_url
  warn 'Usage: ruby notify_slack_release.rb <version> <repository> <webhook_url> <highlights> <details> [docs_url] [warning] [migration_commands]'
  exit 1
end

release_url = "https://github.com/#{repository}/releases/tag/#{version}"
now = Time.now
date_text = "#{ordinal_day(now.day)} #{now.strftime('%B %Y')}"

highlight_text = escape_md(bulletize(highlights))
details_text = escape_md(bulletize(details))

if warning.to_s.strip.size.positive? || migration_commands.to_s.strip.size.positive?
  breaking_lines = []
  breaking_lines << escape_md(warning) if warning.to_s.strip.size.positive?
  if migration_commands.to_s.strip.size.positive?
    cmd_lines = migration_commands.to_s.lines.map(&:strip).reject(&:empty?).map { |cmd| "`#{cmd}`" }
    breaking_lines << "🔄 Migration Required — run the following:\n#{cmd_lines.join("\n")}"
  end
  breaking_text = breaking_lines.join("\n")
else
  breaking_text = "✅ No breaking changes\nNo migrations, rake tasks, or application changes are required when upgrading."
end

buttons = [
  {
    type: 'button',
    text: { type: 'plain_text', text: '🏷️ View Release', emoji: true },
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

blocks = [
  {
    type: 'header',
    text: { type: 'plain_text', text: "🚀 Catalyst #{version} released", emoji: true }
  }
]

if highlight_text.strip.size.positive?
  blocks << {
    type: 'section',
    text: { type: 'mrkdwn', text: "✨ *Highlights*\n\n#{highlight_text}" }
  }
end

blocks << { type: 'divider' }
blocks << {
  type: 'section',
  text: { type: 'mrkdwn', text: "⚠️ *Breaking Changes*\n\n#{breaking_text}" }
}

if details_text.strip.size.positive?
  blocks << { type: 'divider' }
  blocks << {
    type: 'section',
    text: { type: 'mrkdwn', text: "📋 *Details*\n\n#{details_text}" }
  }
end

blocks << { type: 'divider' }
blocks << {
  type: 'actions',
  elements: buttons
}
blocks << {
  type: 'context',
  elements: [
    { type: 'mrkdwn', text: "Released on *#{date_text}*" }
  ]
}

payload = { blocks: blocks }

uri = URI(webhook_url)
http = Net::HTTP.new(uri.host, uri.port)
http.use_ssl = uri.scheme == 'https'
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
