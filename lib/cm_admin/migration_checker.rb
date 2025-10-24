module CmAdmin
  class MigrationChecker
    class << self
      def check_pending_migrations!
        return unless Rails.env.development?

        missing_tables = find_missing_tables
        return if missing_tables.empty?

        display_missing_tables_warning(missing_tables)
      end

      private

      def find_missing_tables
        migration_tables = extract_tables_from_migrations
        missing = []

        migration_tables.each do |table_name|
          missing << table_name unless table_exists?(table_name)
        end

        missing.sort
      end

      def extract_tables_from_migrations
        migrations_path = File.expand_path('../generators/cm_admin/templates/migrations', __dir__)
        return [] unless Dir.exist?(migrations_path)

        tables = []
        Dir.glob(File.join(migrations_path, '*.rb')).each do |file|
          content = File.read(file)

          # Extract table names from create_table calls
          content.scan(/create_table\s+:(\w+)/) do |match|
            tables << match[0]
          end

          # Also check for add_column calls (for existing tables)
          content.scan(/add_column\s+:(\w+)/) do |match|
            tables << match[0]
          end
        end

        tables.uniq
      end

      def table_exists?(table_name)
        ActiveRecord::Base.connection.table_exists?(table_name)
      rescue StandardError => e
        Rails.logger.debug("CmAdmin: Could not check for table #{table_name}: #{e.message}")
        true # Assume it exists to avoid false warnings
      end

      def display_missing_tables_warning(missing_tables)
        puts "\n\e[31m⚠️  The following tables from cm-admin have changed since the last migration:\e[0m\n\n"

        missing_tables.each do |table_name|
          puts "  - #{table_name}"
        end

        puts "\n"
        puts "-" * 80
      end
    end
  end
end
