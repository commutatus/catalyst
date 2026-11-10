require "erb"

module CmAdmin
  # Detects which of the engine's migration templates the host app is missing
  # (warned about on development boot) and renders them into db/migrate for
  # `rails cm_admin:install_migrations`.
  module Migrations
    TEMPLATES_PATH = File.expand_path("../generators/cm_admin/templates/migrations", __dir__)
    MIGRATION_CLASS_PATTERN = /class\s+(\w+)\s*<\s*ActiveRecord::Migration/

    class << self
      def check_pending_migrations!
        return unless Rails.env.development?

        pending_migrations = pending
        display_pending_migrations_warning(pending_migrations) if pending_migrations.any?
      end

      # A template is pending when the app has no migration file for its class
      # in db/migrate - detection is file-based only, no schema inspection.
      def pending(migrate_dir: default_migrate_dir)
        return [] unless migrate_dir

        template_paths.reject do |path|
          migration_name = migration_name_for(File.read(path))
          migration_name && migration_file_exists?(migrate_dir, migration_name)
        end.map { |path| File.basename(path, ".tt") }
      end

      def install_pending!(migrate_dir = default_migrate_dir)
        install(pending(migrate_dir: migrate_dir), migrate_dir)
      end

      # Returns the paths of the generated files. Templates that are unknown,
      # already present in migrate_dir, or need generator context are skipped.
      def install(template_names, migrate_dir)
        FileUtils.mkdir_p(migrate_dir)
        version = next_version(migrate_dir)

        template_names.filter_map do |template_name|
          path = write_migration(template_name, migrate_dir, version)
          version += 1 if path
          path
        end
      end

      private

      def default_migrate_dir
        Rails.root&.join("db/migrate")
      end

      def template_paths
        Dir.glob(File.join(TEMPLATES_PATH, "*.tt")).sort
      end

      def migration_name_for(source)
        source[MIGRATION_CLASS_PATTERN, 1]&.underscore
      end

      def migration_file_exists?(migrate_dir, migration_name)
        Dir.glob(File.join(migrate_dir.to_s, "*_#{migration_name}.rb")).any?
      end

      def write_migration(template_name, migrate_dir, version)
        source = render(template_name)
        return unless source

        migration_name = migration_name_for(source)
        unless migration_name
          warn "cm_admin: skipping #{template_name} - no migration class found in the template."
          return
        end

        if migration_file_exists?(migrate_dir, migration_name)
          puts "cm_admin: #{migration_name} already exists in db/migrate, skipping."
          return
        end

        File.join(migrate_dir.to_s, "#{version}_#{migration_name}.rb").tap do |path|
          File.write(path, source)
        end
      end

      def render(template_name)
        template_path = File.join(TEMPLATES_PATH, "#{template_name}.tt")
        return unless File.exist?(template_path)

        ERB.new(File.read(template_path), trim_mode: "-").result(TemplateContext.new.binding_for_template)
      rescue NameError => e
        warn "cm_admin: skipping #{template_name} - it requires generator context " \
             "(#{e.message}). Run its cm_admin generator instead."
        nil
      end

      # Starts after the newest existing version so generated files never
      # collide with, or sort before, migrations already in the app.
      def next_version(migrate_dir)
        timestamp = Time.now.utc.strftime("%Y%m%d%H%M%S").to_i
        latest = Dir.glob(File.join(migrate_dir.to_s, "*.rb")).filter_map do |file|
          File.basename(file)[/\A(\d+)_/, 1]&.to_i
        end.max
        [timestamp, latest.to_i + 1].max
      end

      def display_pending_migrations_warning(pending_migrations)
        puts "\n\e[31m⚠️  The following cm-admin migrations may not be applied:\e[0m\n\n"
        pending_migrations.each { |migration_name| puts "  - #{migration_name}" }
        puts "\nRun `rails cm_admin:install_migrations` to copy them into db/migrate.\n\n"
        puts "-" * 80
      end
    end

    # Empty binding so templates cannot reach this module's own methods.
    class TemplateContext
      def binding_for_template = binding
    end
  end
end
