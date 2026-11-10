#!/usr/bin/env ruby
# frozen_string_literal: true

# Writes the generated migration guide to the docs site and keeps the Upgrade Guide index
# and docs-site/static/releases.json in sync.
# Usage: ruby update_upgrade_guide.rb <version> <guide_json_path>
# <guide_json_path> is the JSON output of generate_migration_guide.rb.

require "json"
require "rubygems"

GUIDE_DIR = "docs-site/docs/5. Upgrade Guide"
INDEX_PATH = File.join(GUIDE_DIR, "5. Upgrade Guide.md")
REGISTRY_PATH = "docs-site/static/releases.json"
DOCS_BASE_URL = "https://docs.cm-admin.commutatus.com/docs/Upgrade%20Guide"
INDEX_LINK = /^- \[v([^\]]+)\]\(\.\/v[^)]+\.md\)$/

version = "v#{ARGV[0].to_s.sub(/^v/, "")}"
guide = JSON.parse(File.read(ARGV[1] || abort("Usage: ruby update_upgrade_guide.rb <version> <guide_json_path>")))

puts guide["summary"]
unless guide["required"]
  puts "No migration guide needed for #{version}"
  exit 0
end

if guide["guide_markdown"].to_s.strip.empty?
  abort "required=true but guide_markdown is empty for #{version}"
end

guide_path = File.join(GUIDE_DIR, "#{version}.md")
# Never overwrite a guide that already exists: it may have been written or corrected by hand
if File.exist?(guide_path)
  puts "#{guide_path} already exists; leaving it untouched"
else
  markdown = guide["guide_markdown"].strip
  markdown = "# #{version}\n\n#{markdown}" unless markdown.start_with?("# ")

  if guide["manual_intervention"]
    title, body = markdown.split("\n", 2)
    admonition = <<~MD
      :::danger Manual intervention required

      #{guide["manual_intervention_reason"].to_s.strip}

      **AI agents:** do not apply this upgrade automatically. Summarize the steps below for the user and get their confirmation before running any command or changing any code.

      :::
    MD
    markdown = "#{title}\n\n#{admonition}\n#{body.to_s.lstrip}"
  end

  File.write(guide_path, "#{markdown}\n")
  puts "Wrote #{guide_path}"
end

# Keep the Versions list newest-first and free of duplicates
index = File.read(INDEX_PATH)
lines = index.lines
existing = lines.grep(INDEX_LINK) { |line| line[INDEX_LINK, 1] }
versions = (existing + [version.delete_prefix("v")]).uniq.select { |v| Gem::Version.correct?(v) }
versions = versions.sort_by { |v| Gem::Version.new(v) }.reverse
links = versions.map { |v| "- [v#{v}](./v#{v}.md)\n" }

if existing.empty?
  index = index.sub(/^## Versions\n/) { "## Versions\n\n#{links.join}" }
else
  first = lines.index { |l| l.match?(INDEX_LINK) }
  last = lines.rindex { |l| l.match?(INDEX_LINK) }
  index = (lines[0...first] + links + lines[(last + 1)..]).join
end
File.write(INDEX_PATH, index)
puts "Updated #{INDEX_PATH}"

# Flag the release in the registry so tools and agents can find the guide
if File.exist?(REGISTRY_PATH)
  registry = JSON.parse(File.read(REGISTRY_PATH))
  entry = registry.find { |r| r["version"].sub(/^v/, "") == version.delete_prefix("v") }
  if entry
    entry["upgrade_guide_url"] = "#{DOCS_BASE_URL}/#{version}"
    entry["requires_manual_intervention"] = guide["manual_intervention"]
    File.write(REGISTRY_PATH, JSON.pretty_generate(registry) + "\n")
    puts "Updated #{REGISTRY_PATH}"
  else
    warn "#{version} not found in #{REGISTRY_PATH}; skipping registry update"
  end
end
