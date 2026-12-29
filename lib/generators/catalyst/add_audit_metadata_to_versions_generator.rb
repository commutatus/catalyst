require "rails/generators"
require "rails/generators/active_record"

module Catalyst
  module Generators
    # Adds `action_type` and `action_name` columns to the PaperTrail `versions`
    # table so that Catalyst can record queryable audit metadata for every CRUD
    # and custom-action mutation. Once these columns exist, the engine's
    # `has_paper_trail` wrapper (see `lib/catalyst.rb`) automatically populates
    # them from `Catalyst::Current` — no per-model configuration required.
    class AddAuditMetadataToVersionsGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def add_audit_metadata
        unless versions_table_exists?
          say "\n⚠️  The `versions` table does not exist. Install PaperTrail first " \
              "(e.g. `rails generate paper_trail:install` + `rails db:migrate`), then re-run this generator."
          return
        end

        @missing = missing_columns
        if @missing.empty?
          say "\n✅ The `versions` table already has action_type and action_name columns."
          return
        end

        say "\nFound `versions` table missing audit metadata columns: #{@missing.join(", ")}"

        # Not the current time, which another migration created in the same second may already use.
        version = ActiveRecord::Generators::Base.next_migration_number(File.join(destination_root, "db/migrate"))
        migration_file = "db/migrate/#{version}_add_audit_metadata_to_versions.rb"

        template "migrations/add_audit_metadata_to_versions.tt", migration_file

        say "\n✅ Migration created: #{migration_file}"
        say "⚙️  Run `rails db:migrate`\n"
      end

      private

      # Exposed to the template via `binding` (Rails::Generators passes the
      # generator's instance binding to `template`).
      attr_reader :missing

      def versions_table_exists?
        ActiveRecord::Base.connection.table_exists?(:versions)
      end

      def missing_columns
        existing = ActiveRecord::Base.connection.columns(:versions).map(&:name)
        %w[action_type action_name].reject { |c| existing.include?(c) }
      end
    end
  end
end
