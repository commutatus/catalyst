module CmAdmin
  class MigrationChecker
    MIGRATIONS_PATH = File.expand_path("../generators/cm_admin/templates/migrations", __dir__)
    MIGRATION_CLASS_PATTERN = /class\s+(\w+)\s*<\s*ActiveRecord::Migration/

    class << self
      def check_pending_migrations!
        return unless Rails.env.development?

        pending = pending_migrations
        display_pending_migrations_warning(pending) if pending.any?
      end

      # A template is pending when the app has no migration file for its class
      # in db/migrate - detection is file-based only, no schema inspection.
      def pending_migrations(migrate_dir: default_migrate_dir)
        return [] unless migrate_dir

        template_paths.reject do |path|
          migration_name = migration_name_for(File.read(path))
          migration_name && migration_file_exists?(migrate_dir, migration_name)
        end.map { |path| File.basename(path, ".tt") }
      end

      def template_path(template_name)
        File.join(MIGRATIONS_PATH, "#{template_name}.tt")
      end

      def migration_name_for(source)
        source[MIGRATION_CLASS_PATTERN, 1]&.underscore
      end

      def migration_file_exists?(migrate_dir, migration_name)
        Dir.glob(File.join(migrate_dir.to_s, "*_#{migration_name}.rb")).any?
      end

      def default_migrate_dir
        Rails.root&.join("db/migrate")
      end

      private

      def template_paths
        Dir.glob(File.join(MIGRATIONS_PATH, "*.tt")).sort
      end

      def display_pending_migrations_warning(pending_migrations)
        puts "\n\e[31m⚠️  The following cm-admin migrations may not be applied:\e[0m\n\n"
        pending_migrations.each { |migration_name| puts "  - #{migration_name}" }
        puts "\nRun `rails cm_admin:install_migrations` to copy them into db/migrate.\n\n"
        puts "-" * 80
      end
    end
  end
end
