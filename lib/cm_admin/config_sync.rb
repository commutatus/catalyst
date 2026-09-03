# frozen_string_literal: true

require 'fileutils'

module CmAdmin
  # Syncs config folders bundled with the gem (e.g. `.hatchbox`) into the app
  # root. A single `.catalyst-config` marker at app root tracks the gem's
  # CONFIG_VERSION so drift is detected when the gem updates.
  module ConfigSync
    CONFIG_FOLDERS = %i[hatchbox].freeze
    MARKER_FILE = '.catalyst-config'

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

      def outdated
        return [] if synced?
        CONFIG_FOLDERS.select { |folder| File.directory?(File.join(app_dir, ".#{folder}")) }
      end

      def sync!(folder:)
        source = File.expand_path("../../.#{folder}", __dir__)
        target = File.join(app_dir, ".#{folder}")
        FileUtils.mkdir_p(target)
        Dir.children(target).each { |entry| FileUtils.rm_rf(File.join(target, entry)) }
        Dir.children(source).each { |entry| FileUtils.cp_r(File.join(source, entry), target) }
        File.write(marker_path, "#{version}\n")
        true
      end

      def check_config_sync!
        return unless Rails.env.development?

        outdated.each do |folder|
          puts "\n\e[33m⚠️  cm-admin .#{folder} config folder is out of date\e[0m"
          puts "  Run `rake cm_admin:config:sync` and commit the changes.\n\n"
          puts '-' * 80
        end
      end
    end
  end
end
