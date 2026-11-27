require "erb"

module Catalyst
  module Upgrade
    # Renders the engine's migration templates into the host app's db/migrate,
    # backing `rails catalyst:install_migrations`.
    class MigrationInstaller
      class << self
        def install_pending!(migrate_dir = MigrationChecker.default_migrate_dir)
          install(MigrationChecker.pending_migrations(migrate_dir: migrate_dir, strict: true), migrate_dir)
        end

        # Returns the paths of the generated files. Templates that are unknown,
        # already present in migrate_dir, or need generator context are skipped.
        def install(template_names, migrate_dir)
          FileUtils.mkdir_p(migrate_dir)
          version = next_version(migrate_dir)

          MigrationChecker.install_order(template_names).filter_map do |template_name|
            path = write_migration(template_name, migrate_dir, version)
            version += 1 if path
            path
          end
        end

        private

        def write_migration(template_name, migrate_dir, version)
          source = render(template_name)
          return unless source

          migration_name = MigrationChecker.migration_name_for(source)
          unless migration_name
            warn "catalyst: skipping #{template_name} - no migration class found in the template."
            return
          end

          if MigrationChecker.migration_file_exists?(migrate_dir, migration_name)
            puts "catalyst: #{migration_name} already exists in db/migrate, skipping."
            return
          end

          File.join(migrate_dir.to_s, "#{version}_#{migration_name}.rb").tap do |path|
            File.write(path, source)
          end
        end

        # Templates that read generator-only locals (e.g. `missing`) and must be
        # installed through their own generator.
        GENERATOR_ONLY_TEMPLATES = %w[add_audit_metadata_to_versions].freeze

        def render(template_name)
          if GENERATOR_ONLY_TEMPLATES.include?(template_name)
            warn "catalyst: skipping #{template_name} - it needs generator context. " \
                 "Run `rails generate catalyst:#{template_name}` instead."
            return
          end

          template_path = MigrationChecker.template_path(template_name)
          return unless File.exist?(template_path)

          ERB.new(File.read(template_path), trim_mode: "-").result(TemplateContext.new.binding_for_template)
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
      end

      # Empty binding so templates cannot reach the installer's own methods.
      class TemplateContext
        def binding_for_template = binding
      end
    end
  end
end
