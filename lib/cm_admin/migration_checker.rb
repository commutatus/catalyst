module CmAdmin
  class MigrationChecker
    DEFAULT_MIGRATIONS_PATH = File.expand_path("../generators/cm_admin/templates/migrations", __dir__)

    class << self
      def check_pending_migrations!
        return unless Rails.env.development?

        pending_changes = find_pending_changes
        return if pending_changes.empty?

        display_pending_changes_warning(pending_changes)
      end

      private

      def find_pending_changes(migrations_path = DEFAULT_MIGRATIONS_PATH)
        return [] unless Dir.exist?(migrations_path)

        templates = Dir.glob(File.join(migrations_path, "*.tt")).to_h { |file| [File.basename(file, ".tt"), File.read(file)] }

        pending_migrations = []
        templates.each do |migration_name, content|
          next if superseded?(migration_name, templates)

          operations = parse_migration_operations(forward_migration_body(content))

          has_pending = operations.any? { |op| check_operation(op) }
          pending_migrations << migration_name if has_pending
        end

        pending_migrations
      end

      # Only the forward migration (`def up` / `def change`) describes schema changes
      # that may be pending. Parsing the whole template also matched the rollback
      # (`def down`) operations, flagging already-applied migrations whose `down`
      # would undo them.
      def forward_migration_body(content)
        content[/^  def up\s*\n(.*?)^  end$/m, 1] ||
          content[/^  def change\s*\n(.*?)^  end$/m, 1] ||
          content
      end

      def superseded?(migration_name, templates)
        created_tables = templates[migration_name].scan(/create_table\s+:(\w+)/).flatten
        templates.any? { |name, content| name != migration_name && content.scan(/drop_table\s+:(\w+)/).flatten.intersect?(created_tables) }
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

      def display_pending_changes_warning(pending_migrations)
        puts "\n\e[31m⚠️  The following cm-admin migrations may not be applied:\e[0m\n\n"

        pending_migrations.each do |migration_name|
          puts "  - #{migration_name}"
        end

        puts "\n"
        puts "-" * 80
      end
    end
  end
end
