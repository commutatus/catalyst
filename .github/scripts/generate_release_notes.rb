#!/usr/bin/env ruby
# frozen_string_literal: true

require 'net/http'
require 'json'
require 'uri'

# Generate AI-powered release notes
# Returns: { full: "GitHub release notes", slack: "Slack-friendly summary" }
class ReleaseNotesGenerator
  def initialize(api_key:, model:, repo:, current_version:, previous_version: nil)
    @api_key = api_key
    @model = model
    @repo = repo
    @current_version = current_version
    @previous_version = previous_version
  end

  def generate
    commits = fetch_commits
    return fallback_output(commits) if commits.empty?

    ai_response = call_openrouter(commits)
    parse_response(ai_response)
  rescue => e
    warn "AI failed: #{e.message}"
    fallback_output(commits || fetch_commits)
  end

  private

  def fetch_commits
    range = @previous_version ? "#{@previous_version}..HEAD" : 'HEAD~20'
    `git log #{range} --pretty=format:"- %s (%h)" --no-merges 2>/dev/null`.split("\n")
  end

  def call_openrouter(commits)
    prompt = <<~PROMPT
      Generate release notes for #{@current_version} of #{@repo}.

      Commits:
      #{commits.join("\n")}

      Output format:
      ## What's Changed
      ### Features
      - changes
      ### Fixes
      - fixes
      ---SLACK---
      #{@current_version} Released
      - top 3-5 changes
      Details: https://github.com/#{@repo}/releases/tag/#{@current_version}
    PROMPT

    uri = URI('https://openrouter.ai/api/v1/chat/completions')
    http = Net::HTTP.new(uri.host, uri.port, use_ssl: true)
    http.read_timeout = 60

    response = http.post(
      uri.path,
      {
        model: @model,
        messages: [{ role: 'user', content: prompt }],
        max_tokens: 1000,
        temperature: 0.7
      }.to_json,
      {
        'Authorization' => "Bearer #{@api_key}",
        'Content-Type' => 'application/json',
        'HTTP-Referer' => "https://github.com/#{@repo}"
      }
    )

    JSON.parse(response.body).dig('choices', 0, 'message', 'content')
  end

  def parse_response(content)
    full, slack = content.to_s.split('---SLACK---').map(&:strip)
    
    slack ||= begin
      bullets = full.lines.grep(/^-\s/).first(5)
      ["#{@current_version} Released", *bullets, "Details: https://github.com/#{@repo}/releases/tag/#{@current_version}"].join("\n")
    end

    { full: full, slack: slack }
  end

  def fallback_output(commits)
    return { full: "Release #{@current_version}", slack: "#{@current_version} Released" } if commits.empty?

    full = ["## What's Changed", *commits.first(10)].join("\n")
    slack = ["#{@current_version} Released", *commits.first(3).map { |c| c.sub(/\(\w+\)/, '') }].join("\n")
    
    { full: full, slack: slack }
  end
end

# CLI
if __FILE__ == $PROGRAM_NAME
  abort 'Usage: generate_release_notes.rb <version> [previous_version]' unless ARGV[0]
  abort 'OPENROUTER_API_KEY required' unless ENV['OPENROUTER_API_KEY']

  generator = ReleaseNotesGenerator.new(
    api_key: ENV['OPENROUTER_API_KEY'],
    model: ENV['OPENROUTER_MODEL'],
    repo: ENV['GITHUB_REPOSITORY'],
    current_version: ARGV[0],
    previous_version: ARGV[1]
  )

  puts JSON.generate(generator.generate)
end
