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
      # in db/migrate AND its operations are not already applied in the schema.
      def pending_migrations(migrate_dir: default_migrate_dir)
        return [] unless migrate_dir

        template_paths.reject do |path|
          content = File.read(path)
          migration_name = migration_name_for(content)
          (migration_name && migration_file_exists?(migrate_dir, migration_name)) ||
            !has_pending_operations?(content)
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

      def has_pending_operations?(content)
        parse_migration_operations(content).any? { |op| check_operation(op) }
      end

      # operations used so far.
      OPERATION_PATTERNS = {
        create_table: {regex: /create_table\s+:(\w+)/, keys: [:table]},
        add_column: {regex: /add_column\s+:(\w+),\s+:(\w+)/, keys: %i[table column]},
        add_index_with_name: {regex: /add_index\s+:(\w+),\s*\[.*?\].*?name:\s*:(\w+)/m, keys: %i[table index_name]},
        rename_column: {regex: /rename_column\s+:(\w+),\s+:(\w+),\s+:(\w+)/, keys: %i[table old_column new_column]},
        remove_column: {regex: /remove_column\s+:(\w+),\s+:(\w+)/, keys: %i[table column]},
        add_reference: {regex: /add_reference\s+:(\w+),\s+:(\w+)/, keys: %i[table reference]}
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
        add_column: ->(op) { table_exists?(op[:table]) && !column_exists?(op[:table], op[:column]) },
        add_index_with_name: ->(op) { table_exists?(op[:table]) && !index_exists_by_name?(op[:table], op[:index_name]) },
        rename_column: ->(op) { table_exists?(op[:table]) && column_exists?(op[:table], op[:old_column]) && !column_exists?(op[:table], op[:new_column]) },
        remove_column: ->(op) { table_exists?(op[:table]) && column_exists?(op[:table], op[:column]) },
        add_reference: ->(op) { table_exists?(op[:table]) && !column_exists?(op[:table], "#{op[:reference]}_id") }
      }.freeze

      def check_operation(operation)
        rule = CHECK_RULES[operation[:type]]
        return if rule.nil?

        instance_exec(operation, &rule)
      rescue => e
        Rails.logger.debug("CmAdmin: Error checking operation #{operation.inspect}: #{e.message}")
      end

      def table_exists?(table_name)
        ActiveRecord::Base.connection.table_exists?(table_name)
      end

      def column_exists?(table_name, column_name)
        ActiveRecord::Base.connection.column_exists?(table_name, column_name)
      end

      def index_exists_by_name?(table_name, index_name)
        indexes = ActiveRecord::Base.connection.indexes(table_name)
        indexes.any? { |idx| idx.name == index_name.to_s }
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
