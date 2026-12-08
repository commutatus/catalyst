require "rails/generators"

module Catalyst
  module Generators
    class AddTrackableColumnsGenerator < Rails::Generators::Base
      def add_trackable_columns
        Rails.application.eager_load!

        models_missing_columns = find_trackable_models_missing_columns
        if models_missing_columns.empty?
          say "\n✅ All trackable models already have created_by_id and updated_by_id columns."
          return
        end

        say "\nFound #{models_missing_columns.size} model(s) missing trackable columns:"
        models_missing_columns.each do |model, missing|
          say "  - #{model.name}: missing #{missing.join(", ")}"
        end

        timestamp = Time.current.strftime("%Y%m%d%H%M%S")
        migration_name = next_migration_name
        migration_file = "db/migrate/#{timestamp}_#{migration_name}.rb"

        create_file migration_file, build_migration_content(models_missing_columns, migration_name)

        say "\n✅ Migration created: #{migration_file}"
        say "⚙️  Run `rails db:migrate`\n"
      end

      private

      def find_trackable_models_missing_columns
        seen_tables = Set.new

        ActiveRecord::Base.descendants.each_with_object({}) do |model, result|
          next unless model.include?(Trackable)
          next unless model.table_exists?
          next unless seen_tables.add?(model.table_name)

          missing = []
          missing << "created_by_id" unless model.column_names.include?("created_by_id")
          missing << "updated_by_id" unless model.column_names.include?("updated_by_id")

          result[model] = missing if missing.any?
        end
      end

      def next_migration_name
        base = "add_trackable_columns_to_models"
        migrate_dir = File.join(destination_root, "db/migrate")
        existing = Dir.glob("#{migrate_dir}/*_*.rb").map { |f| File.basename(f, ".rb") }
        matched = existing.select { |name| name.end_with?(base) || name.match?(/#{base}_v\d+/) }
        say "  Existing trackable migrations found: #{matched}" if matched.any?
        return base unless matched.any?

        max_version = matched.filter_map do |name|
          name.match(/#{base}_v(\d+)$/)&.captures&.first&.to_i
        end.max || 0

        max_version.zero? ? "#{base}_v2" : "#{base}_v#{max_version + 1}"
      end

      def build_migration_content(models_missing_columns, migration_name)
        changes = models_missing_columns.map do |model, missing|
          table = model.table_name
          lines = missing.map do |col|
            reference = col.delete_suffix("_id")
            "    add_reference :#{table}, :#{reference}, foreign_key: { to_table: :users }"
          end
          lines.join("\n")
        end.join("\n\n")

        class_name = migration_name.camelize

        <<~RUBY
          class #{class_name} < ActiveRecord::Migration[#{Rails::VERSION::STRING.to_f}]
            def change
          #{changes}
            end
          end
        RUBY
      end
    end
  end
end
