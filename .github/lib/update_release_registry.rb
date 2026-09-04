#!/usr/bin/env ruby
# frozen_string_literal: true

# Appends release metadata to docs-site/docs/Changelog/releases.json
# Usage: ruby update_release_registry.rb <version> <warning> <migration_commands>

require 'json'

version = ARGV[0] || ''
warning = ARGV[1] || ''
migration_commands = ARGV[2] || ''

registry_path = File.expand_path('docs-site/docs/Changelog/releases.json', Dir.pwd)
month = Time.now.utc.strftime('%Y-%m')

entry = {
  version: version,
  date: Time.now.utc.strftime('%Y-%m-%d'),
  has_breaking_changes: warning.to_s.strip.size.positive?,
  has_migrations: migration_commands.to_s.strip.size.positive?,
  warning: warning.to_s.strip.empty? ? nil : warning.strip,
  docs_url: "https://cm-admin-docs.commutatus.com/docs/Changelog/#{month}"
}

registry = if File.exist?(registry_path)
             JSON.parse(File.read(registry_path))
           else
             []
           end

registry.reject! { |r| r['version'] == version }
registry.unshift(entry.transform_keys(&:to_s))
registry.sort_by! { |r| r['version'] }

File.write(registry_path, JSON.pretty_generate(registry) + "\n")
puts "Updated releases.json with #{version}"
