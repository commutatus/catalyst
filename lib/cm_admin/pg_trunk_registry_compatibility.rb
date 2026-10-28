module CmAdmin
  # pg_trunk 0.2.0 installs its registry hooks through class methods on
  # `ActiveRecord::SchemaMigration`. Rails 8.1 changed `create_table` and
  # `drop_table` to instance methods, so the `pg_trunk` registry table is no
  # longer created automatically. Without that table, the first
  # `create_function` / `create_trigger` fails in both migrations and
  # `db:schema:load`.
  #
  # These hooks are idempotent; they only create the registry table if absent.
  module PgTrunkSchemaMigrationCompatibility
    def create_table(...)
      super
      PGTrunk::Registry.create_table if defined?(PGTrunk::Registry)
    end

    def drop_table(...)
      PGTrunk::Registry.drop_table if defined?(PGTrunk::Registry)
      super
    end
  end

  # `db:schema:load` evaluates `schema.rb` before it creates the schema
  # migration table, so the registry must exist before the schema block runs.
  # Both `ActiveRecord::Schema.define` and `ActiveRecord::Schema[version]` are
  # entry points used by generated schema files.
  module PgTrunkSchemaCompatibility
    def define(...)
      ensure_pg_trunk_registry
      super
    end

    def [](...)
      ensure_pg_trunk_registry
      super
    end

    private

    def ensure_pg_trunk_registry
      return unless defined?(PGTrunk::Registry)

      # pg_trunk's registry has a foreign key to schema_migrations, so that
      # table must exist first on a brand-new database.
      ActiveRecord::Base.connection_pool.schema_migration.create_table
      PGTrunk::Registry.create_table
    end
  end
end

ActiveSupport.on_load(:active_record) do
  if defined?(PGTrunk::Registry)
    ActiveRecord::SchemaMigration.prepend(CmAdmin::PgTrunkSchemaMigrationCompatibility) if defined?(ActiveRecord::SchemaMigration)
    ActiveRecord::Schema.singleton_class.prepend(CmAdmin::PgTrunkSchemaCompatibility) if defined?(ActiveRecord::Schema)
  end
end
