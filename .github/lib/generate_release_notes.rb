#!/usr/bin/env ruby
# frozen_string_literal: true

# Generates well-formatted release notes using OpenRouter API.
# Usage: ruby generate_release_notes.rb <version> <git_log_path> [pr_bodies_path] [docs_diff_path]
# Context files are passed as paths (not contents) to avoid the ~128KB per-argument OS limit.
# Outputs JSON to stdout: { "docs_markdown": "...", "slack_highlights": "...", "slack_details": [...], "warning": "...", "migration_commands": [...] }

require "json"
require "date"

require_relative "open_router_service"

# Per-section character budgets keep the prompt bounded so the model always
# has room to return the complete JSON payload instead of being truncated.
SECTION_CHAR_LIMITS = {
  git_log: 6_000,
  pr_bodies: 50_000,
  docs_diff: 100_000
}.freeze

def truncate_input(text, limit)
  text = text.to_s
  (text.length <= limit) ? text : "#{text[0...limit]}\n[... truncated]"
end

def build_prompt(version, git_log, pr_bodies = "", docs_diff = "", release_date = Date.today.to_s)
  sections = []
  sections << "Git log (last 50 commits since last tag):\n#{truncate_input(git_log, SECTION_CHAR_LIMITS[:git_log])}" if git_log&.strip&.size&.positive?
  sections << "Merged PR bodies:\n#{truncate_input(pr_bodies, SECTION_CHAR_LIMITS[:pr_bodies])}" if pr_bodies&.strip&.size&.positive?
  sections << "Docs site changes (diff):\n#{truncate_input(docs_diff, SECTION_CHAR_LIMITS[:docs_diff])}" if docs_diff&.strip&.size&.positive?

  template_path = File.expand_path("../prompts/prompt_template.txt", __dir__)
  template = File.read(template_path)
  template.gsub("{VERSION}", version)
    .gsub("{DATE}", release_date)
    .gsub("{SECTIONS}", sections.join("\n\n"))
end

# Returns nil on any failure so the caller falls back to the raw changelog.
def call_openrouter(prompt)
  OpenRouterService.new(title: "catalyst-release-notes").structured_chat(
    schema_name: :release_notes,
    temperature: 0.3,
    read_timeout: 120,
    messages: [
      {role: "system",
       content: "You are a technical writer who creates clear, " \
                 "concise release notes."},
      {role: "user", content: prompt}
    ]
  )
rescue OpenRouterService::Error => e
  warn "OpenRouter call failed: #{e.message}"
  nil
end

def fallback_output(version, git_log)
  lines = git_log.lines.map(&:strip).reject(&:empty?)
  {
    "docs_markdown" => git_log,
    "slack_highlights" => "New release #{version} is now available.",
    "slack_details" => lines.first(8),
    "warning" => nil,
    "migration_commands" => nil
  }
end

def read_context(path)
  return "" if path.nil? || path.empty? || !File.exist?(path)

  File.read(path)
end

version = ARGV[0] || "unknown"
git_log = read_context(ARGV[1])
pr_bodies = read_context(ARGV[2])
docs_diff = read_context(ARGV[3])

prompt = build_prompt(version, git_log, pr_bodies, docs_diff)
result = call_openrouter(prompt) || fallback_output(version, git_log)

puts JSON.generate(result)
