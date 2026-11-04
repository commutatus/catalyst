#!/usr/bin/env ruby
# frozen_string_literal: true

# Generates an upgrade / migration guide for a release using the OpenRouter API.
# Usage: ruby generate_migration_guide.rb <version> <context_dir>
# <context_dir> is the directory written by collect_context.sh and collect_migration_context.sh.
# Outputs JSON to stdout:
#   { "required": bool, "manual_intervention": bool, "manual_intervention_reason": "...",
#     "summary": "...", "guide_markdown": "..." }
# Exits non-zero when no guide could be generated, so the release is never documented
# with a fabricated "no action needed" answer.

require "net/http"
require "uri"
require "json"
require "date"

API_ENDPOINT = "https://openrouter.ai/api/v1/chat/completions"
MODEL = ENV.fetch("OPENROUTER_MODEL", nil).to_s.strip.then { |m| m.empty? ? "openai/gpt-6-luna" : m }
MAX_OUTPUT_TOKENS = 80_000

# Per-section character budgets keep the prompt bounded so the model always
# has room to return the complete JSON payload instead of being truncated.
SECTIONS = [
  ["Code diff stat (engine code since previous release)", "code_diff_stat", 15_000],
  ["Code diff (engine code since previous release)", "code_diff", 250_000],
  ["Git log (commits since previous release)", "git_log", 6_000],
  ["Merged PR bodies", "pr_bodies", 50_000],
  ["Docs site changes (diff)", "docs_diff", 60_000],
  ["Generators page headings (link anchors)", "generators", 5_000],
  ["Reference guide (style example from an earlier release, not part of this release)", "reference_guide", 20_000]
].freeze

def read_context(dir, name)
  path = File.join(dir, name)
  File.exist?(path) ? File.read(path) : ""
end

def truncate_input(text, limit)
  (text.length <= limit) ? text : "#{text[0...limit]}\n[... truncated]"
end

def build_prompt(version, context_dir)
  prev_version = read_context(context_dir, "prev_tag").strip
  sections = SECTIONS.filter_map do |title, file, limit|
    content = read_context(context_dir, file)
    "#{title}:\n#{truncate_input(content, limit)}" unless content.strip.empty?
  end

  File.read(File.expand_path("../prompts/migration_guide_prompt.txt", __dir__))
    .gsub("{VERSION}", version)
    .gsub("{PREV_VERSION}", prev_version.empty? ? "the previous release" : prev_version)
    .gsub("{DATE}", Date.today.to_s)
    .gsub("{SECTIONS}", sections.join("\n\n"))
end

def response_format
  {
    type: "json_schema",
    json_schema: {
      name: "migration_guide",
      strict: true,
      schema: {
        type: "object",
        properties: {
          required: {type: "boolean"},
          manual_intervention: {type: "boolean"},
          manual_intervention_reason: {type: %w[string null]},
          summary: {type: "string"},
          guide_markdown: {type: %w[string null]}
        },
        required: %w[required manual_intervention manual_intervention_reason summary guide_markdown],
        additionalProperties: false
      }
    }
  }
end

def call_openrouter(prompt)
  api_key = ENV.fetch("OPENROUTER_API_KEY") { abort "OPENROUTER_API_KEY not set" }

  uri = URI(API_ENDPOINT)
  http = Net::HTTP.new(uri.host, uri.port)
  http.use_ssl = true
  http.read_timeout = 300

  request = Net::HTTP::Post.new(uri)
  request["Content-Type"] = "application/json"
  request["Authorization"] = "Bearer #{api_key}"
  request["HTTP-Referer"] = "https://github.com/commutatus/cm-admin"
  request["X-Title"] = "catalyst-migration-guide"
  request.body = JSON.generate({
    model: MODEL,
    messages: [
      {role: "system", content: "You are a senior Rails engineer and technical writer who writes precise, " \
                                "step-by-step upgrade guides."},
      {role: "user", content: prompt}
    ],
    temperature: 0.2,
    max_tokens: MAX_OUTPUT_TOKENS,
    response_format:
  })

  response = http.request(request)
  abort "OpenRouter API error: #{response.code} #{response.message}" unless response.is_a?(Net::HTTPSuccess)

  data = JSON.parse(response.body)
  abort "OpenRouter response truncated (max_tokens hit)" if data.dig("choices", 0, "finish_reason") == "length"
  content = data.dig("choices", 0, "message", "content") or abort "OpenRouter returned no content"

  JSON.parse(content.gsub(/^```json\s*\n?/, "").gsub(/\n?```\s*$/, ""))
end

version = ARGV[0] or abort "Usage: ruby generate_migration_guide.rb <version> <context_dir>"
context_dir = ARGV[1] || "/tmp/release-context"

result = call_openrouter(build_prompt(version, context_dir))
abort "Model marked the guide as required but returned no markdown" if result["required"] && result["guide_markdown"].to_s.strip.empty?

puts JSON.generate(result)
