# frozen_string_literal: true

require 'fileutils'

module CmAdmin
  # Syncs config folders bundled with the gem (e.g. `.hatchbox`) into the app
  # root. A single `.catalyst-config` marker at app root tracks the gem's
  # CONFIG_VERSION so drift is detected when the gem updates.
  module ConfigSync
    MARKER_FILE = '.catalyst-config'
    SOURCE_DIR = File.expand_path('../../catalyst-config', __dir__)

    class << self
      def app_dir
        Rails.root.to_s
      end

      def version
        CmAdmin::CONFIG_VERSION
      end

      def marker_path
        File.join(app_dir, MARKER_FILE)
      end

      def synced?
        return false unless File.exist?(marker_path)

        Gem::Version.new(File.read(marker_path).strip) >= Gem::Version.new(version)
      rescue ArgumentError
        false
      end

      def sync!
        Dir.children(SOURCE_DIR).each do |entry|
          source = File.join(SOURCE_DIR, entry)
          target = File.join(app_dir, entry)
          FileUtils.rm_rf(target)
          FileUtils.cp_r(source, target)
        end
        File.write(marker_path, "#{version}\n")
        true
      end

      def check_config_sync!
        return unless Rails.env.development?
        return if synced?

        puts "\n\e[33m⚠️  Catalyst Config is out of date\e[0m"
        puts "  Run `rake cm_admin:config:sync` and commit the changes.\n\n"
        puts '-' * 80
      end
    end
  end
end
