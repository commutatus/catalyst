# frozen_string_literal: true

require 'fileutils'
require 'digest'
require 'find'

module CmAdmin
  # Syncs config folders bundled with the gem (e.g. `.hatchbox`) into the app
  # root. A single `.deploy-config` marker at app root tracks a SHA256 checksum
  # of the bundled deploy-config directory so drift is detected when the gem
  # updates without requiring a manual version bump.
  module ConfigDeploySync
    MARKER_FILE = '.deploy-config'
    SOURCE_DIR = File.expand_path('../../deploy-config', __dir__)

    class << self
      def app_dir
        Rails.root.to_s
      end

      def marker_path
        File.join(app_dir, MARKER_FILE)
      end

      def synced?
        return false unless File.exist?(marker_path)

        expected = File.read(marker_path).strip
        !expected.empty? && checksum(SOURCE_DIR) == expected && deployed_checksum == expected
      rescue StandardError
        false
      end

      def sync!
        Dir.children(SOURCE_DIR).each do |entry|
          source = File.join(SOURCE_DIR, entry)
          target = File.join(app_dir, entry)
          FileUtils.rm_rf(target)
          FileUtils.cp_r(source, target)
        end
        File.write(marker_path, "#{checksum(SOURCE_DIR)}\n")
        true
      end

      def check_config_deploy_sync!
        return unless Rails.env.development?
        return if synced?

        puts "\n\e[33m⚠️  Deploy Config is out of date\e[0m"
        puts "  Run `rails cm_admin:deploy_config:sync` and commit the changes.\n\n"
        puts '-' * 80
      end

      def checksum(dir)
        digest = Digest::SHA256.new
        Find.find(dir).sort.each do |path|
          next unless File.file?(path)

          digest.update(path.sub("#{dir}/", ''))
          digest.file(path)
        end
        digest.hexdigest
      rescue StandardError
        ''
      end

      def deployed_checksum
        digest = Digest::SHA256.new
        Dir.children(SOURCE_DIR).sort.each do |entry|
          target = File.join(app_dir, entry)
          next unless File.exist?(target)

          if File.directory?(target)
            Find.find(target).sort.each do |path|
              next unless File.file?(path)

              digest.update(path.sub("#{app_dir}/", ''))
              digest.file(path)
            end
          else
            digest.update(entry)
            digest.file(target)
          end
        end
        digest.hexdigest
      rescue StandardError
        ''
      end
    end
  end
end
