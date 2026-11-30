require_relative "names"

module Catalyst
  module Upgrade
    # Rewrites stored Catalyst class names (CmRole) to Catalyst ones (Catalyst::Role): polymorphic
    # *_type columns in every table, and the engine's columns that hold a class name. The upgrade
    # migration does this once; run it again after deploying, for rows that servers on the previous
    # release wrote in the meantime.
    module ClassNameBackfill
      CLASS_NAME_COLUMNS = {
        ct_permissions: %i[ar_model_name],
        ct_page_views: %i[ar_model_name associated_ar_model_name],
        ct_form_drafts: %i[ar_model_name],
        ct_file_exports: %i[associated_model_name],
        ct_file_imports: %i[associated_model_name]
      }.freeze

      module_function

      # Returns {"table.column" => rows updated} for the columns that had old names.
      def run(connection = ActiveRecord::Base.connection, renames = Names::MODELS)
        columns(connection).each_with_object({}) do |(table, column), updated|
          quoted_column = connection.quote_column_name(column)
          cases = renames.map { |old_name, new_name| "WHEN #{connection.quote(old_name)} THEN #{connection.quote(new_name)}" }.join(" ")
          count = connection.update(<<~SQL.squish)
            UPDATE #{connection.quote_table_name(table)} SET #{quoted_column} = CASE #{quoted_column} #{cases} END
            WHERE #{quoted_column} IN (#{renames.keys.map { |name| connection.quote(name) }.join(", ")})
          SQL
          updated["#{table}.#{column}"] = count if count.positive?
        end
      end

      def columns(connection)
        polymorphic = connection.tables.flat_map do |table|
          names = connection.columns(table).map(&:name)
          names.select { |name| name.end_with?("_type") && names.include?(name.delete_suffix("_type") + "_id") }.map { |name| [table, name] }
        end
        class_name_columns = CLASS_NAME_COLUMNS.flat_map do |table, names|
          next [] unless connection.table_exists?(table)

          names.select { |name| connection.column_exists?(table, name) }.map { |name| [table.to_s, name.to_s] }
        end
        (polymorphic + class_name_columns).uniq
      end
    end
  end
end
