require "erb"

module CmAdmin
  class MigrationChecker
    MIGRATIONS_PATH = File.expand_path("../generators/cm_admin/templates/migrations", __dir__)

    class << self
      def check_pending_migrations!
        return unless Rails.env.development?

        pending_changes = pending_migrations
        return if pending_changes.empty?

        display_pending_changes_warning(pending_changes)
      end

      # A template is pending when the app has no migration file for its class
      # in db/migrate - detection is file-based only, no schema inspection.
      def pending_migrations(migrate_dir: default_migrate_dir)
        return [] unless Dir.exist?(MIGRATIONS_PATH)
        return [] unless migrate_dir

        Dir.glob(File.join(MIGRATIONS_PATH, "*.tt")).filter_map do |file|
          next if generated_file_exists?(File.read(file), migrate_dir)

          File.basename(file, ".tt")
        end
      end

      private

      def default_migrate_dir
        Rails.root&.join("db/migrate")
      end

      def generated_file_exists?(template_content, migrate_dir)
        class_name = template_content[/class\s+(\w+)\s*<\s*ActiveRecord::Migration/, 1]
        return false unless class_name

        Dir.glob(File.join(migrate_dir.to_s, "*_#{class_name.underscore}.rb")).any?
      end

      def display_pending_changes_warning(pending_migrations)
        puts "\n\e[31m⚠️  The following cm-admin migrations may not be applied:\e[0m\n\n"

        pending_migrations.each do |migration_name|
          puts "  - #{migration_name}"
        end

        puts "\nRun `rails cm_admin:install_migrations` to copy them into db/migrate.\n\n"
        puts "-" * 80
      end
    end
  end

  # Copies the engine's migration templates that MigrationChecker flags as
  # pending into the host app's db/migrate directory via
  # `rails cm_admin:install_migrations`.
  class MigrationInstaller
    class << self
      # Renders each pending template into `migrate_dir` and returns the paths
      # of the generated migration files. Templates already copied into the app
      # or that need generator-specific context are skipped.
      def install_pending!(migrate_dir = Rails.root.join("db/migrate"))
        install(MigrationChecker.pending_migrations(migrate_dir: migrate_dir), migrate_dir)
      end

      def install(template_names, migrate_dir)
        FileUtils.mkdir_p(migrate_dir)
        version = next_version(migrate_dir)

        template_names.filter_map do |name|
          source = render(File.join(MigrationChecker::MIGRATIONS_PATH, "#{name}.tt"))
          next unless source

          migration_name = source[/class\s+(\w+)\s*<\s*ActiveRecord::Migration/, 1]&.underscore
          unless migration_name
            warn "cm_admin: skipping #{name} - no migration class found in the template."
            next
          end

          if existing_file(migrate_dir, migration_name)
            puts "cm_admin: #{migration_name} already exists in db/migrate, skipping."
            next
          end

          path = File.join(migrate_dir.to_s, "#{version}_#{migration_name}.rb")
          File.write(path, source)
          version += 1
          path
        end
      end

      private

      def render(template_path)
        return unless File.exist?(template_path)

        ERB.new(File.read(template_path), trim_mode: "-").result(binding)
      rescue => e
        warn "cm_admin: skipping #{File.basename(template_path, ".tt")} - it requires generator " \
             "context (#{e.message}). Run its cm_admin generator instead."
        nil
      end

      def existing_file(migrate_dir, migration_name)
        Dir.glob(File.join(migrate_dir.to_s, "*_#{migration_name}.rb")).first
      end

      def next_version(migrate_dir)
        timestamp = Time.now.utc.strftime("%Y%m%d%H%M%S").to_i
        latest = Dir.glob(File.join(migrate_dir.to_s, "*.rb")).filter_map do |file|
          File.basename(file)[/\A(\d+)_/, 1]&.to_i
        end.max
        [timestamp, (latest || 0) + 1].max
      end
    end
  end
end
