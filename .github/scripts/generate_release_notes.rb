#!/usr/bin/env ruby
# frozen_string_literal: true

# Generates well-formatted release notes using OpenRouter API.
# Usage: ruby generate_release_notes.rb <version> <git_log> [pr_bodies] [docs_diff]
# Outputs JSON to stdout: { "docs_markdown": "...", "slack_summary": "...", "slack_highlights": [...], "warning": "...", "migration_commands": [...] }

require 'net/http'
require 'uri'
require 'json'

API_ENDPOINT = 'https://openrouter.ai/api/v1/chat/completions'
MODEL = ENV.fetch('OPENROUTER_MODEL', 'anthropic/claude-3.5-haiku')

def build_prompt(version, git_log, pr_bodies = '', docs_diff = '')
  sections = []
  sections << "Git log (last 50 commits since last tag):\n#{git_log}" if git_log&.strip&.size&.positive?
  sections << "Merged PR bodies:\n#{pr_bodies}" if pr_bodies&.strip&.size&.positive?
  sections << "Docs site changes (diff):\n#{docs_diff}" if docs_diff&.strip&.size&.positive?

  template_path = File.expand_path('../prompts/prompt_template.txt', __dir__)
  template = File.read(template_path)
  template.gsub('{VERSION}', version).gsub('{SECTIONS}', sections.join("\n\n"))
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
  request['X-Title'] = 'catalyst-release-notes'
  request.body = JSON.generate({
                                 model: MODEL,
                                 messages: [
                                   { role: 'system',
                                     content: 'You are a technical writer who creates clear, ' \
                                              'concise release notes.' },
                                   { role: 'user', content: prompt }
                                 ],
                                 temperature: 0.3,
                                 max_tokens: 5000,
                                 response_format: {
                                   type: 'json_schema',
                                   json_schema: {
                                     name: 'release_notes',
                                     strict: true,
                                     schema: {
                                       type: 'object',
                                       properties: {
                                         docs_markdown: { type: 'string' },
                                         slack_summary: { type: 'string' },
                                         slack_highlights: {
                                           type: 'array',
                                           items: { type: 'string' }
                                         },
                                         warning: {
                                           type: %w[string null]
                                         },
                                         migration_commands: {
                                           type: %w[array null],
                                           items: { type: 'string' }
                                         }
                                       },
                                       required: %w[docs_markdown slack_summary slack_highlights warning migration_commands],
                                       additionalProperties: false
                                     }
                                   }
                                 }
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

def fallback_output(version, git_log)
  {
    'docs_markdown' => git_log,
    'slack_summary' => "New release #{version} is now available.",
    'slack_highlights' => git_log.lines.first(5).map(&:strip).reject(&:empty?),
    'warning' => nil,
    'migration_commands' => nil
  }
end

version = ARGV[0] || 'unknown'
git_log = ARGV[1] || ''
pr_bodies = ARGV[2] || ''
docs_diff = ARGV[3] || ''

prompt = build_prompt(version, git_log, pr_bodies, docs_diff)
result = call_openrouter(prompt) || fallback_output(version, git_log)

puts JSON.generate(result)
