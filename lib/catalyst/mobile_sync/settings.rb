# frozen_string_literal: true

require "yaml"
require "uri"

module Catalyst
  module MobileSync
    # The host app's `config/catalyst_mobile.yml`, with defaults filled in and every value checked,
    # so a typo stops the sync with a message instead of producing an app that fails to build.
    class Settings
      DEFAULT_BACKGROUND_COLOR = "#1A1D1F"
      DEFAULT_OUTPUT_DIR = "mobile"
      DEFAULT_MOUNT_PATH = "/catalyst"
      # The Android emulator reaches the host machine at 10.0.2.2, not localhost.
      DEFAULT_BASE_URLS = {"ios" => "http://localhost:3000", "android" => "http://10.0.2.2:3000"}.freeze
      DEFAULT_IOS_SIGNING_GIT_URL = "git@github.com:commutatus/better-platforms-ios-certificates.git"
      DEFAULT_IOS_SIGNING_BRANCH = "fastlane-match-ios-signing"
      KNOWN_KEYS = %w[app_name ios android base_url mount_path logo background_color version build_number output_dir github_actions staging].freeze
      STAGING_KEYS = %w[app_name base_url].freeze
      STAGING_ID_SUFFIX = ".staging"
      BUNDLE_ID = /\A[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+\z/
      APPLICATION_ID = /\A[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+\z/
      GIT_BRANCH = %r{\A[A-Za-z0-9_-]+(/[A-Za-z0-9_.-]+)*\z}
      # Play Store version codes stop at 2,100,000,000.
      MAX_BUILD_NUMBER = 2_100_000_000

      attr_reader :app_name, :ios_bundle_id, :android_application_id, :ios_base_url, :android_base_url,
        :ios_signing_git_url, :ios_signing_branch, :mount_path, :logo, :background_color, :version, :build_number, :output_dir, :github_actions,
        :staging_app_name, :staging_base_url

      def self.load(path, default_mount_path: nil)
        data = YAML.safe_load_file(path) || {}
        raise SettingsError, "#{path} must be a list of `key: value` settings" unless data.is_a?(Hash)

        new(data, default_mount_path:)
      rescue Psych::Exception => e
        raise SettingsError, "#{path} is not valid YAML: #{e.message}"
      end

      def initialize(data, default_mount_path: nil)
        data = data.transform_keys(&:to_s)
        unknown = data.keys - KNOWN_KEYS
        raise SettingsError, "unknown setting#{"s" if unknown.many?}: #{unknown.join(", ")}" if unknown.any?

        ios = platform(data, "ios")
        android = platform(data, "android")
        staging = platform(data, "staging")
        unknown_staging = staging.keys - STAGING_KEYS
        raise SettingsError, "unknown staging setting#{"s" if unknown_staging.many?}: #{unknown_staging.join(", ")}" if unknown_staging.any?

        @app_name = data["app_name"].to_s.strip
        @ios_bundle_id = ios["bundle_id"].to_s
        @android_application_id = android["application_id"].to_s
        @ios_base_url = base_url(data, ios, "ios")
        @android_base_url = base_url(data, android, "android")
        @ios_signing_git_url = (ios["signing_git_url"].presence || DEFAULT_IOS_SIGNING_GIT_URL).to_s.strip
        @ios_signing_branch = (ios["signing_branch"].presence || DEFAULT_IOS_SIGNING_BRANCH).to_s.strip
        @mount_path = (data["mount_path"].presence || default_mount_path.presence || DEFAULT_MOUNT_PATH).to_s
        @logo = data["logo"].presence
        @background_color = (data["background_color"].presence || DEFAULT_BACKGROUND_COLOR).to_s.upcase
        @version = (data["version"].presence || "1.0.0").to_s
        @build_number = (data["build_number"].presence || 1).to_s
        @output_dir = (data["output_dir"].presence || DEFAULT_OUTPUT_DIR).to_s
        @github_actions = data.fetch("github_actions") { !@output_dir.split("/").include?("..") }
        @staging_app_name = (staging["app_name"].presence || "#{@app_name} Staging").to_s.strip
        @staging_base_url = staging["base_url"].presence&.to_s&.chomp("/")
        validate!
      end

      def staging_ios_bundle_id
        ios_bundle_id + STAGING_ID_SUFFIX
      end

      def staging_android_application_id
        android_application_id + STAGING_ID_SUFFIX
      end

      def background_rgb
        background_color.delete_prefix("#").scan(/../).map(&:hex)
      end

      def to_h
        {
          app_name:, ios_bundle_id:, android_application_id:, ios_base_url:, android_base_url:,
          ios_signing_git_url:, ios_signing_branch:, mount_path:, logo:, background_color:, version:, build_number:, output_dir:, github_actions:,
          staging_app_name:, staging_base_url:
        }
      end

      private

      def platform(data, name)
        value = data[name] || {}
        raise SettingsError, "`#{name}` must be a group of settings" unless value.is_a?(Hash)

        value.transform_keys(&:to_s)
      end

      def base_url(data, platform_data, name)
        (platform_data["base_url"].presence || data["base_url"].presence || DEFAULT_BASE_URLS.fetch(name)).to_s.chomp("/")
      end

      def validate!
        check(app_name.present? && !app_name.match?(/[\r\n]/), "app_name", app_name, "the name shown under the app icon, on one line")
        check(ios_bundle_id.match?(BUNDLE_ID), "ios.bundle_id", ios_bundle_id,
          "a reverse-domain id such as com.example.admin (letters, digits, hyphens and dots)")
        check(android_application_id.match?(APPLICATION_ID), "android.application_id", android_application_id,
          "a reverse-domain id such as com.example.admin (letters, digits and underscores; each part starts with a letter)")
        {"ios.base_url" => ios_base_url, "android.base_url" => android_base_url}.each do |key, url|
          check(http_url?(url), key, url, "an http(s) URL with no path, such as https://admin.example.com")
        end
        check(ios_signing_git_url.match?(/\A\S+\z/), "ios.signing_git_url", ios_signing_git_url,
          "the git URL of the repository holding the iOS signing files, such as git@github.com:acme/ios-certificates.git")
        check(ios_signing_branch.match?(GIT_BRANCH), "ios.signing_branch", ios_signing_branch,
          "a git branch name such as fastlane-match-ios-signing")
        check(staging_app_name.present? && !staging_app_name.match?(/[\r\n]/), "staging.app_name", staging_app_name, "the name shown under the staging app's icon, on one line")
        check(staging_base_url.nil? || http_url?(staging_base_url), "staging.base_url", staging_base_url, "an http(s) URL with no path, such as https://staging.example.com")
        check(mount_path.match?(%r{\A(/[A-Za-z0-9_.~-]+)+\z}), "mount_path", mount_path, "the path Catalyst::Engine is mounted at, such as /catalyst")
        check(background_color.match?(/\A#\h{6}\z/), "background_color", background_color, "a six-digit hex colour such as \"#1A1D1F\" (in quotes)")
        check(version.match?(/\A\d+(\.\d+){0,2}\z/), "version", version, "up to three numbers separated by dots, such as 1.2.0")
        check(build_number.match?(/\A[1-9]\d*\z/) && build_number.to_i <= MAX_BUILD_NUMBER, "build_number", build_number,
          "a whole number from 1 to #{MAX_BUILD_NUMBER}")
        check(!output_dir.start_with?("/"), "output_dir", output_dir, "a path relative to the app's root")
        check([true, false].include?(github_actions), "github_actions", github_actions, "true or false")
        check(!github_actions || !output_dir.split("/").include?(".."), "output_dir", output_dir,
          "a path inside the app's root when github_actions is true")
      end

      def http_url?(value)
        uri = URI.parse(value)
        uri.is_a?(URI::HTTP) && uri.host.present? && uri.userinfo.nil? && uri.path.empty? && uri.query.nil? && uri.fragment.nil?
      rescue URI::InvalidURIError
        false
      end

      def check(valid, key, value, expected)
        return if valid

        raise SettingsError, "`#{key}` is #{value.to_s.empty? ? "missing" : value.inspect}. It must be #{expected}."
      end
    end
  end
end
