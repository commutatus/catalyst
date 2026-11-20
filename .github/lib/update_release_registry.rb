#!/usr/bin/env ruby
# frozen_string_literal: true

# Appends release metadata to docs-site/static/releases.json
# Usage: ruby update_release_registry.rb <version> <warning> <migration_commands>

require 'json'
require 'rubygems'

version = ARGV[0] || ''
# Store versions without the leading "v" so consumers can compare them numerically
version = version.sub(/^v/, '')
warning = ARGV[1] || ''
migration_commands = ARGV[2] || ''

registry_path = File.expand_path('docs-site/static/releases.json', Dir.pwd)
month = Time.now.utc.strftime('%Y-%m')

entry = {
  version: version,
  date: Time.now.utc.strftime('%Y-%m-%d'),
  has_breaking_changes: warning.to_s.strip.size.positive?,
  has_migrations: migration_commands.to_s.strip.size.positive?,
  docs_url: "https://docs.cm-admin.commutatus.com/docs/release-notes/#{month}"
}

registry = if File.exist?(registry_path)
             JSON.parse(File.read(registry_path))
           else
             []
           end

registry.reject! { |r| r['version'].sub(/^v/, '') == version }
registry.unshift(entry.transform_keys(&:to_s))
registry.sort_by! { |r| Gem::Version.new(r['version'].sub(/^v/, '')) }

File.write(registry_path, JSON.pretty_generate(registry) + "\n")
puts "Updated releases.json with #{version}"
