require_relative "names"

module Catalyst
  module Upgrade
    # Views under the old table names keep servers still running the previous release working
    # during a rolling deploy. RenameCmTablesToCatalyst creates them; DropCmCompatibilityViews drops them.
    module CompatibilityViews
      TABLES = Names::TABLES
      COLUMNS = Names::COLUMNS

      module_function

      def create(connection)
        return unless postgresql?(connection)

        TABLES.each do |old_table, new_table|
          next if !connection.table_exists?(new_table) || connection.view_exists?(old_table) || connection.table_exists?(old_table)

          create_view(connection, old_table, new_table)
        end
      end

      def drop(connection)
        return unless postgresql?(connection)

        TABLES.each_key { |old_table| connection.execute("DROP VIEW IF EXISTS #{connection.quote_table_name(old_table)}") }
      end

      def create_view(connection, old_table, new_table)
        columns = connection.columns(new_table)
        select_list = columns.map do |column|
          old_column = COLUMNS.key(column.name)
          old_column ? "#{connection.quote_column_name(column.name)} AS #{connection.quote_column_name(old_column)}" : connection.quote_column_name(column.name)
        end
        connection.execute("CREATE VIEW #{connection.quote_table_name(old_table)} AS SELECT #{select_list.join(", ")} FROM #{connection.quote_table_name(new_table)}")

        # A view has no column defaults of its own, so inserts through it would get NULLs.
        columns.each do |column|
          next if column.name == "id" || (column.default.nil? && column.default_function.nil?)

          default = column.default_function || connection.quote(column.default)
          view_column = COLUMNS.key(column.name) || column.name
          connection.execute("ALTER VIEW #{connection.quote_table_name(old_table)} ALTER COLUMN #{connection.quote_column_name(view_column)} SET DEFAULT #{default}")
        end
      end

      def postgresql?(connection)
        connection.adapter_name.match?(/postg/i)
      end
    end
  end
end
