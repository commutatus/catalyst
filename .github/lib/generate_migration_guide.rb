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

require "json"
require "date"

require_relative "open_router_service"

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

# Any failure fails the job: the release is never documented with a fabricated
# "no action needed" answer.
def call_openrouter(prompt)
  OpenRouterService.new(title: "catalyst-migration-guide").structured_chat(
    schema_name: :migration_guide,
    temperature: 0.2,
    messages: [
      {role: "system", content: "You are a senior Rails engineer and technical writer who writes precise, " \
                                "step-by-step upgrade guides."},
      {role: "user", content: prompt}
    ]
  )
rescue OpenRouterService::Error => e
  abort e.message
end

version = ARGV[0] or abort "Usage: ruby generate_migration_guide.rb <version> <context_dir>"
context_dir = ARGV[1] || "/tmp/release-context"

result = call_openrouter(build_prompt(version, context_dir))
abort "Model marked the guide as required but returned no markdown" if result["required"] && result["guide_markdown"].to_s.strip.empty?

puts JSON.generate(result)
