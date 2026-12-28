require "tsort"
require_relative "names"

module Catalyst
  module Upgrade
    class MigrationChecker
      MIGRATIONS_PATH = File.expand_path("../../generators/catalyst/templates/migrations", __dir__)
      MIGRATION_CLASS_PATTERN = /class\s+(\w+)\s*<\s*ActiveRecord::Migration/

      # Installing a superseded template alongside the migration that replaces
      # it either conflicts with it (the creates below would make the rename's
      # guards skip, stranding data) or recreates a table the superseder drops.
      SUPERSEDED_BY = {
        "create_ct_index_preferences" => "ct_page_view",
        "create_ct_file_imports" => "rename_file_import_and_export_tables",
        "migrate_file_exports" => "rename_file_import_and_export_tables"
      }.freeze

      # Until RenameCmTablesToCatalyst has run, tables and columns still have their pre-rename
      # names, which count as the same table or column.
      LEGACY_TABLES = Names::TABLES.invert.freeze
      LEGACY_COLUMNS = Names::COLUMNS.invert.freeze

      # Runs before every other pending engine migration, which name tables by their Catalyst names.
      RENAME_TEMPLATE = "rename_cm_tables_to_catalyst"

      # Templates that are only offered from a Catalyst version on. The compatibility views must outlive
      # every server still running a release from before the table rename.
      AVAILABLE_FROM = {
        "drop_cm_compatibility_views" => "11.0.0"
      }.freeze

      LEGACY_MIGRATION_NAMES = {
        "add_created_by_to_ct_comments" => "add_created_by_to_cm_comments",
        "add_is_catalyst_ai_enabled_to_ct_roles" => "add_is_catalyst_ai_enabled_to_cm_roles",
        "add_notification_emails_to_ct_cron_jobs" => "add_notification_emails_to_cm_cron_jobs",
        "add_recipient_to_ct_webhook_events" => "add_recipient_to_cm_webhook_events",
        "add_unique_index_to_ct_permissions" => "add_unique_index_to_cm_permissions",
        "create_ct_comments" => "create_cm_comments",
        "create_ct_cron_job_logs" => "create_cm_cron_job_logs",
        "create_ct_cron_jobs" => "create_cm_cron_jobs",
        "create_ct_email_logs" => "create_cm_email_logs",
        "create_ct_index_preferences" => "create_cm_index_preferences",
        "create_ct_notifiables" => "create_cm_notifiables",
        "create_ct_oauth_tables" => "create_cm_oauth_tables",
        "create_ct_platform_settings" => "create_cm_platform_settings",
        "create_ct_prompts" => "create_cm_prompts",
        "create_ct_support_ticket_employees" => "create_cm_support_ticket_employees",
        "create_ct_support_tickets" => "create_cm_support_tickets",
        "create_ct_user_mentions" => "create_cm_user_mentions",
        "create_ct_webhook_events" => "create_cm_webhook_events",
        "create_join_table_ct_role_ct_user_group" => "create_join_table_cm_role_ct_user_group"
      }.freeze

      # Output tables of each superseder — their presence means it already ran,
      # so the superseded template stays excluded even without a migration file.
      SUPERSEDER_TABLES = {
        "ct_page_view" => %w[ct_page_views]
      }.freeze

      class << self
        def check_pending_migrations!
          return unless Rails.env.development?

          pending = pending_migrations
          display_pending_migrations_warning(pending) if pending.any?
        end

        # A template is pending when the app has no migration file for its class
        # in db/migrate AND its operations are not already applied in the schema.
        def pending_migrations(migrate_dir: default_migrate_dir, strict: false)
          return [] unless migrate_dir

          pending = template_paths.reject do |path|
            content = File.read(path)
            migration_name = migration_name_for(content)
            (migration_name && migration_file_exists?(migrate_dir, migration_name)) ||
              !has_pending_operations?(content, strict: strict)
          end.map { |path| File.basename(path, ".tt") }

          install_order(pending.reject { |name| superseded?(name, pending, migrate_dir, strict: strict) })
        end

        # Orders templates so each comes after the templates creating the tables
        # its foreign keys point at or it inserts into; otherwise alphabetical. Without this,
        # migrate_ct_cron_job_logs would be versioned before migrate_ct_cron_jobs.
        def install_order(template_names)
          creators = {}
          sources = template_names.to_h do |name|
            path = template_path(name)
            source = File.exist?(path) ? forward_source(File.read(path)) : ""
            source.scan(/create_table\s+:(\w+)/) { |(table)| creators[table] ||= name }
            [name, source]
          end

          dependencies = sources.to_h do |name, source|
            tables = foreign_key_tables(source) + inserted_tables(source)
            [name, tables.filter_map { |table| creators[table] }.uniq - [name]]
          end

          ordered = TSort.tsort(
            ->(&block) { template_names.each(&block) },
            ->(name, &block) { dependencies.fetch(name, []).each(&block) }
          )
          ordered.partition { |name| name == RENAME_TEMPLATE }.flatten
        end

        def template_path(template_name)
          File.join(MIGRATIONS_PATH, "#{template_name}.tt")
        end

        def migration_name_for(source)
          source[MIGRATION_CLASS_PATTERN, 1]&.underscore
        end

        def migration_file_exists?(migrate_dir, migration_name)
          [migration_name, LEGACY_MIGRATION_NAMES[migration_name]].compact.uniq.any? do |name|
            Dir.glob(File.join(migrate_dir.to_s, "*_#{name}.rb")).any? do |file|
              File.basename(file).match?(/\A\d+_#{name}\.rb\z/)
            end
          end
        end

        def default_migrate_dir
          Rails.root&.join("db/migrate")
        end

        private

        def template_paths
          Dir.glob(File.join(MIGRATIONS_PATH, "*.tt")).sort.select { |path| available?(File.basename(path, ".tt")) }
        end

        def available?(template_name)
          version = AVAILABLE_FROM[template_name]
          version.nil? || Gem::Version.new(Catalyst::VERSION) >= Gem::Version.new(version)
        end

        def has_pending_operations?(content, strict:)
          parse_migration_operations(forward_source(content)).any? { |op| check_operation(op, strict: strict) }
        end

        # A superseded template is dropped when its superseder is itself pending,
        # has a migration file, or already produced its tables.
        def superseded?(template_name, pending, migrate_dir, strict:)
          superseder = SUPERSEDED_BY[template_name]
          return false unless superseder
          return true if pending.include?(superseder)

          superseder_name = migration_name_for(File.read(template_path(superseder)))
          return true if superseder_name && migration_file_exists?(migrate_dir, superseder_name)

          SUPERSEDER_TABLES.fetch(superseder, []).any? { |table| table_exists?(table) }
        rescue => e
          raise if strict

          Rails.logger.debug("Catalyst: Error checking superseded migration #{template_name}: #{e.message}")
          false
        end

        # Tables referenced by `foreign_key: true` (inferred from the reference
        # name, as Rails does) or `foreign_key: { to_table: ... }`.
        def foreign_key_tables(source)
          source.scan(/(?:\.references|add_reference\s+:\w+,)\s+:(\w+)(.*)$/).filter_map do |reference, options|
            next unless options.include?("foreign_key:")

            options[/to_table:\s*:(\w+)/, 1] || (reference.pluralize if options.match?(/foreign_key:\s*true/))
          end
        end

        def inserted_tables(source)
          source.scan(/INSERT INTO (\w+)/).flatten
        end

        # `down` undoes the migration, so its operations always look pending
        # against an already-migrated schema. Templates define it after up/change.
        def forward_source(content)
          content.split(/^\s*def\s+down\b/, 2).first
        end

        # operations used so far.
        OPERATION_PATTERNS = {
          create_table: {regex: /create_table\s+:(\w+)/, keys: [:table]},
          create_join_table: {regex: /create_join_table\s+:(\w+),\s+:(\w+)/, keys: %i[table_1 table_2]},
          rename_table: {regex: /rename_table\s+:(\w+),\s+:(\w+)/, keys: %i[old_table new_table]},
          add_column: {regex: /add_column\s+:(\w+),\s+:(\w+)/, keys: %i[table column]},
          add_index_with_name: {regex: /add_index\s+:(\w+),\s*\[.*?\].*?name:\s*:(\w+)/m, keys: %i[table index_name]},
          rename_column: {regex: /rename_column\s+:(\w+),\s+:(\w+),\s+:(\w+)/, keys: %i[table old_column new_column]},
          remove_column: {regex: /remove_column\s+:(\w+),\s+:(\w+)/, keys: %i[table column]},
          add_reference: {regex: /add_reference\s+:(\w+),\s+:(\w+)/, keys: %i[table reference]},
          rename_platform_setting: {regex: /rename_platform_setting\s+"([^"]+)",\s+"([^"]+)"/, keys: %i[old_name new_name]},
          drop_compatibility_view: {regex: /drop_compatibility_view\s+:(\w+)/, keys: [:view]}
        }.freeze

        def parse_migration_operations(content)
          operations = []

          OPERATION_PATTERNS.each do |type, config|
            content.scan(config[:regex]) do |match|
              operation = {type: type}
              config[:keys].each_with_index { |key, idx| operation[key] = match[idx] }
              operations << operation
            end
          end

          operations
        end

        CHECK_RULES = {
          create_table: ->(op) { !table_exists?(op[:table]) },
          create_join_table: ->(op) { !table_exists?(join_table_name(op[:table_1], op[:table_2])) },
          rename_table: ->(op) { raw_table_exists?(op[:old_table]) && !raw_table_exists?(op[:new_table]) },
          add_column: ->(op) { table_exists?(op[:table]) && !column_exists?(op[:table], op[:column]) },
          add_index_with_name: ->(op) { table_exists?(op[:table]) && !index_exists_by_name?(op[:table], op[:index_name]) },
          rename_column: ->(op) { table_exists?(op[:table]) && column_exists?(op[:table], op[:old_column]) && !column_exists?(op[:table], op[:new_column]) },
          remove_column: ->(op) { table_exists?(op[:table]) && column_exists?(op[:table], op[:column]) },
          add_reference: ->(op) { table_exists?(op[:table]) && !column_exists?(op[:table], "#{op[:reference]}_id") },
          rename_platform_setting: ->(op) { platform_setting_exists?(op[:old_name]) && !platform_setting_exists?(op[:new_name]) },
          drop_compatibility_view: ->(op) { ActiveRecord::Base.connection.view_exists?(op[:view]) }
        }.freeze

        # strict is true for `rails catalyst:install_migrations` and false for the
        # development boot warning.
        def check_operation(operation, strict: false)
          rule = CHECK_RULES[operation[:type]]
          return if rule.nil?

          instance_exec(operation, &rule)
        rescue => e
          raise if strict

          Rails.logger.debug("Catalyst: Error checking operation #{operation.inspect}: #{e.message}")
          false
        end

        def table_exists?(table_name)
          !existing_table(table_name).nil?
        end

        def raw_table_exists?(table_name)
          ActiveRecord::Base.connection.table_exists?(table_name)
        end

        def existing_table(table_name)
          legacy = LEGACY_TABLES[table_name.to_s]
          return table_name if raw_table_exists?(table_name)

          legacy if legacy && raw_table_exists?(legacy)
        end

        # Same naming as Rails' create_join_table: sorted names, shared prefix kept once.
        def join_table_name(table_1, table_2)
          [table_1, table_2].sort.join("\0").gsub(/^(.*_)(.+)\0\1(.+)/, '\1\2_\3').tr("\0", "_")
        end

        def column_exists?(table_name, column_name)
          table = existing_table(table_name) || table_name
          legacy = LEGACY_COLUMNS[column_name.to_s]
          connection = ActiveRecord::Base.connection
          connection.column_exists?(table, column_name) || (!legacy.nil? && connection.column_exists?(table, legacy))
        end

        def platform_setting_exists?(name)
          table_name = existing_table("ct_platform_settings")
          return false unless table_name

          settings = Arel::Table.new(table_name)
          ActiveRecord::Base.connection.select_value(settings.project(settings[:id]).where(settings[:slug].eq(name.parameterize))).present?
        end

        def index_exists_by_name?(table_name, index_name)
          names = ActiveRecord::Base.connection.indexes(existing_table(table_name) || table_name).map(&:name)
          names.include?(index_name.to_s) || names.include?(legacy_index_name(index_name.to_s))
        end

        def legacy_index_name(index_name)
          LEGACY_TABLES.merge(LEGACY_COLUMNS).sort_by { |new, _| -new.length }.reduce(index_name) do |name, (new, legacy)|
            name.gsub(/(?<![a-z])#{new}(?![a-z])/, legacy)
          end
        end

        def display_pending_migrations_warning(pending_migrations)
          puts "\n\e[31m⚠️  The following Catalyst migrations may not be applied:\e[0m\n\n"
          pending_migrations.each { |migration_name| puts "  - #{migration_name}" }
          puts "\nRun `rails catalyst:install_migrations` to copy them into db/migrate.\n\n"
          puts "-" * 80
        end
      end
    end
  end
end
