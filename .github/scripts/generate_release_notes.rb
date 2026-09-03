#!/usr/bin/env ruby
# frozen_string_literal: true

# Generates well-formatted release notes using OpenRouter API.
# Usage: ruby generate_release_notes.rb <version> <changelog_content> <git_log> [pr_bodies] [docs_diff]
# Outputs JSON to stdout: { "docs_markdown": "...", "slack_summary": "...", "slack_highlights": [...] }

require 'net/http'
require 'uri'
require 'json'

API_ENDPOINT = 'https://openrouter.ai/api/v1/chat/completions'
MODEL = ENV.fetch('OPENROUTER_MODEL', 'anthropic/claude-3.5-haiku')

def build_prompt(version, changelog_content, git_log, pr_bodies = '', docs_diff = '')
  sections = []
  sections << "Changelog content:\n#{changelog_content}" if changelog_content&.strip&.any?
  sections << "Git log (last 50 commits since last tag):\n#{git_log}" if git_log&.strip&.any?
  sections << "Merged PR bodies:\n#{pr_bodies}" if pr_bodies&.strip&.any?
  sections << "Docs site changes (diff):\n#{docs_diff}" if docs_diff&.strip&.any?

  <<~PROMPT
    You are a release notes generator for cm-admin, a Rails admin panel gem.
    Given the following inputs for version #{version}, generate:

    1. A well-structured Markdown document for the docs page with:
       - A header with the version and date
       - Categorized changes (Features, Bug Fixes, Improvements, Breaking Changes, Documentation)
       - Brief descriptions of each change with context
       - PR/commit references where available
       - If docs changes are included, summarize what documentation was added or updated

    2. A Slack message in mrkdwn format (Slack's markdown) with:
       - A brief summary (1-2 sentences)
       - Key highlights as bullet points (max 5)
       - Keep it concise and readable for Slack

    Return ONLY valid JSON with this exact structure:
    {
      "docs_markdown": "the full markdown for the docs page section",
      "slack_summary": "1-2 sentence summary",
      "slack_highlights": ["bullet 1", "bullet 2", ...]
    }

    #{sections.join("\n\n")}
  PROMPT
end

def call_openrouter(prompt)
  api_key = ENV.fetch('OPENROUTER_API_KEY', nil)
  unless api_key
    warn 'OPENROUTER_API_KEY not set, falling back to raw changelog'
    return nil
  end

  uri = URI(API_ENDPOINT)
  http = Net::HTTP.new(uri.host, uri.port)
  http.use_ssl = true
  http.read_timeout = 30

  request = Net::HTTP::Post.new(uri)
  request['Content-Type'] = 'application/json'
  request['Authorization'] = "Bearer #{api_key}"
  request['HTTP-Referer'] = 'https://github.com/commutatus/cm-admin'
  request['X-Title'] = 'cm-admin-release-notes'
  request.body = JSON.generate({
                                 model: MODEL,
                                 messages: [
                                   { role: 'system',
                                     content: 'You are a technical writer who creates clear, ' \
                                              'concise release notes. Always respond with valid JSON only.' },
                                   { role: 'user', content: prompt }
                                 ],
                                 temperature: 0.3,
                                 max_tokens: 2000
                               })

  response = http.request(request)

  unless response.is_a?(Net::HTTPSuccess)
    warn "OpenRouter API error: #{response.code} #{response.message}"
    return nil
  end

  data = JSON.parse(response.body)
  content = data.dig('choices', 0, 'message', 'content')
  return nil unless content

  # Strip any markdown code fences if present
  content = content.gsub(/^```json\s*\n?/, '').gsub(/\n?```\s*$/, '')
  JSON.parse(content)
rescue StandardError => e
  warn "OpenRouter call failed: #{e.message}"
  nil
end

def fallback_output(version, changelog_content)
  {
    'docs_markdown' => changelog_content,
    'slack_summary' => "New release #{version} is now available.",
    'slack_highlights' => changelog_content.lines.first(5).map(&:strip).reject(&:empty?)
  }
end

version = ARGV[0] || 'unknown'
changelog_content = ARGV[1] || ''
git_log = ARGV[2] || ''
pr_bodies = ARGV[3] || ''
docs_diff = ARGV[4] || ''

prompt = build_prompt(version, changelog_content, git_log, pr_bodies, docs_diff)
result = call_openrouter(prompt) || fallback_output(version, changelog_content)

puts JSON.generate(result)
