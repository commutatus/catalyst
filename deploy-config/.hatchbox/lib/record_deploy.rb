#!/usr/bin/env ruby
# frozen_string_literal: true

# Records a deploy marker in a Sentry-compatible error tracker through the Sentry release API, the same calls as
# `sentry-cli releases new <version>` and `sentry-cli releases deploys <version> new -e <environment>`, for hosts where
# sentry-cli isn't installed. Plain Ruby with no gems, so any Rails app on Hatchbox can copy it.
#
#   SENTRY_AUTH_TOKEN   the project's upload token (required; without it the script skips)
#   SENTRY_URL          the error tracker's base URL (required; without it the script skips)
#   SENTRY_ORG          the organization slug (required; without it the script skips)
#   SENTRY_RELEASE      default HATCHBOX_REVISION, then GIT_SHA, then `git rev-parse HEAD`, then the REVISION file
#
# It never fails a deploy: every problem is printed as a warning and the exit status is 0.

require "json"
require "net/http"
require "time"
require "uri"

module RecordDeploy
  module_function

  def run
    token = ENV.fetch("SENTRY_AUTH_TOKEN", "")
    return warn("record-deploy: SENTRY_AUTH_TOKEN is not set, skipping the deploy marker") if token.empty?

    sentry_url = ENV.fetch("SENTRY_URL", "")
    return warn("record-deploy: SENTRY_URL is not set, skipping the deploy marker") if sentry_url.empty?

    sentry_org = ENV.fetch("SENTRY_ORG", "")
    return warn("record-deploy: SENTRY_ORG is not set, skipping the deploy marker") if sentry_org.empty?

    version = release
    return warn("record-deploy: could not work out the release, skipping the deploy marker") if version.to_s.empty?

    environment = ENV["RAILS_ENV"] || "production"
    base = "#{sentry_url.chomp("/")}/api/0/organizations/#{URI.encode_www_form_component(sentry_org)}/releases/"

    post(URI(base), token, version:) &&
      post(URI("#{base}#{URI.encode_www_form_component(version)}/deploys/"), token,
        environment:, dateFinished: Time.now.utc.iso8601) &&
      puts("record-deploy: recorded #{version} in #{environment}")
  rescue => e
    warn("record-deploy: #{e.class}: #{e.message}")
  end

  def release
    [ENV.fetch("SENTRY_RELEASE", nil), ENV.fetch("HATCHBOX_REVISION", nil), ENV.fetch("GIT_SHA", nil), git_head,
      revision_file].find { |v| !v.to_s.strip.empty? }&.strip
  end

  def git_head
    `git rev-parse HEAD 2>/dev/null`.strip if File.directory?(".git")
  end

  def revision_file
    File.read("REVISION") if File.exist?("REVISION")
  end

  def post(uri, token, body)
    request = Net::HTTP::Post.new(uri, "Authorization" => "Bearer #{token}", "Content-Type" => "application/json")
    request.body = JSON.generate(body)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 5, read_timeout: 10) do |http|
      http.request(request)
    end
    return true if response.is_a?(Net::HTTPSuccess)

    warn("record-deploy: POST #{uri.path} returned #{response.code}: #{response.body.to_s[0, 200]}")
    false
  end
end

RecordDeploy.run
