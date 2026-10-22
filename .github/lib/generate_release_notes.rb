#!/usr/bin/env ruby
# frozen_string_literal: true

# Generates well-formatted release notes using OpenRouter API.
# Usage: ruby generate_release_notes.rb <version> <git_log_path> [pr_bodies_path] [docs_diff_path]
# Context files are passed as paths (not contents) to avoid the ~128KB per-argument OS limit.
# Outputs JSON to stdout: { "docs_markdown": "...", "slack_highlights": "...", "slack_details": [...], "warning": "...", "migration_commands": [...] }

require 'net/http'
require 'uri'
require 'json'
require 'date'

API_ENDPOINT = 'https://openrouter.ai/api/v1/chat/completions'
MODEL = ENV.fetch('OPENROUTER_MODEL', 'openai/gpt-6-luna')
MAX_OUTPUT_TOKENS = 80_000

# Per-section character budgets keep the prompt bounded so the model always
# has room to return the complete JSON payload instead of being truncated.
SECTION_CHAR_LIMITS = {
  git_log: 6_000,
  pr_bodies: 50_000,
  docs_diff: 100_000
}.freeze

def truncate_input(text, limit)
  text = text.to_s
  text.length <= limit ? text : "#{text[0...limit]}\n[... truncated]"
end

def build_prompt(version, git_log, pr_bodies = '', docs_diff = '', release_date = Date.today.to_s)
  sections = []
  sections << "Git log (last 50 commits since last tag):\n#{truncate_input(git_log, SECTION_CHAR_LIMITS[:git_log])}" if git_log&.strip&.size&.positive?
  sections << "Merged PR bodies:\n#{truncate_input(pr_bodies, SECTION_CHAR_LIMITS[:pr_bodies])}" if pr_bodies&.strip&.size&.positive?
  sections << "Docs site changes (diff):\n#{truncate_input(docs_diff, SECTION_CHAR_LIMITS[:docs_diff])}" if docs_diff&.strip&.size&.positive?

  template_path = File.expand_path('../prompts/prompt_template.txt', __dir__)
  template = File.read(template_path)
  template.gsub('{VERSION}', version)
          .gsub('{DATE}', release_date)
          .gsub('{SECTIONS}', sections.join("\n\n"))
end

def response_format
  {
    type: 'json_schema',
    json_schema: {
      name: 'release_notes',
      strict: true,
      schema: {
        type: 'object',
        properties: {
          docs_markdown: { type: 'string' },
          slack_highlights: { type: 'string' },
          slack_details: {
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
        required: %w[docs_markdown slack_highlights slack_details warning migration_commands],
        additionalProperties: false
      }
    }
  }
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
  http.read_timeout = 120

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
                                 max_tokens: MAX_OUTPUT_TOKENS,
                                 response_format:
                               })

  response = http.request(request)

  unless response.is_a?(Net::HTTPSuccess)
    warn "OpenRouter API error: #{response.code} #{response.message}"
    return nil
  end

  data = JSON.parse(response.body)
  warn 'OpenRouter response truncated (max_tokens hit)' if data.dig('choices', 0, 'finish_reason') == 'length'
  content = data.dig('choices', 0, 'message', 'content')
  return nil unless content

  content = content.gsub(/^```json\s*\n?/, '').gsub(/\n?```\s*$/, '')
  JSON.parse(content)
rescue StandardError => e
  warn "OpenRouter call failed: #{e.message}"
  nil
end

def fallback_output(version, git_log)
  lines = git_log.lines.map(&:strip).reject(&:empty?)
  {
    'docs_markdown' => git_log,
    'slack_highlights' => "New release #{version} is now available.",
    'slack_details' => lines.first(8),
    'warning' => nil,
    'migration_commands' => nil
  }
end

def read_context(path)
  return '' if path.nil? || path.empty? || !File.exist?(path)

  File.read(path)
end

version = ARGV[0] || 'unknown'
git_log = read_context(ARGV[1])
pr_bodies = read_context(ARGV[2])
docs_diff = read_context(ARGV[3])

prompt = build_prompt(version, git_log, pr_bodies, docs_diff)
result = call_openrouter(prompt) || fallback_output(version, git_log)

puts JSON.generate(result)
