class AddCmPermissionVersioning < ActiveRecord::Migration[8.1]
  def up
    # pg_trunk keeps its own registry table. Rails only creates it alongside
    # `schema_migrations`, so apps that add pg_trunk later need it bootstrapped
    # before the first function is registered.
    PGTrunk::Registry.create_table

    unless column_exists?(:cm_roles, :permissions_version)
      add_column :cm_roles, :permissions_version, :bigint, null: false, default: 0
    end

    # Older rows were created without a scope. A blank scope used to mean
    # "full access", so backfill them to keep the previous behavior. Any other
    # unknown scope is denied at read time instead of silently becoming `all`.
    execute <<~SQL
      UPDATE cm_permissions
         SET scope_name = 'all'
       WHERE scope_name IS NULL OR scope_name = ''
    SQL

    create_function "cm_admin_bump_permissions_version() trigger" do |f|
      f.language "plpgsql"
      f.body <<~SQL
        BEGIN
          IF TG_OP = 'INSERT' THEN
            UPDATE cm_roles
               SET permissions_version = permissions_version + 1
             WHERE id = NEW.cm_role_id;
            RETURN NEW;
          ELSIF TG_OP = 'DELETE' THEN
            UPDATE cm_roles
               SET permissions_version = permissions_version + 1
             WHERE id = OLD.cm_role_id;
            RETURN OLD;
          ELSE
            UPDATE cm_roles
               SET permissions_version = permissions_version + 1
             WHERE id IN (OLD.cm_role_id, NEW.cm_role_id);
            RETURN NEW;
          END IF;
        END;
      SQL
    end

    create_function "cm_admin_bump_all_permissions_versions() trigger" do |f|
      f.language "plpgsql"
      f.body <<~SQL
        BEGIN
          UPDATE cm_roles
             SET permissions_version = permissions_version + 1;
          RETURN NULL;
        END;
      SQL
    end

    create_trigger :cm_permissions, :cm_permissions_version_insert,
      function: "cm_admin_bump_permissions_version()",
      type: :after,
      events: [:insert],
      for_each: :row

    create_trigger :cm_permissions, :cm_permissions_version_update,
      function: "cm_admin_bump_permissions_version()",
      type: :after,
      events: [:update],
      for_each: :row

    create_trigger :cm_permissions, :cm_permissions_version_delete,
      function: "cm_admin_bump_permissions_version()",
      type: :after,
      events: [:delete],
      for_each: :row

    # TRUNCATE does not fire row-level DML triggers, so it needs a separate
    # statement-level trigger which invalidates every role.
    create_trigger :cm_permissions, :cm_permissions_version_truncate,
      function: "cm_admin_bump_all_permissions_versions()",
      type: :after,
      events: [:truncate]
  end

  def down
    drop_trigger :cm_permissions, :cm_permissions_version_insert, if_exists: true
    drop_trigger :cm_permissions, :cm_permissions_version_update, if_exists: true
    drop_trigger :cm_permissions, :cm_permissions_version_delete, if_exists: true
    drop_trigger :cm_permissions, :cm_permissions_version_truncate, if_exists: true

    drop_function "cm_admin_bump_permissions_version()", if_exists: true
    drop_function "cm_admin_bump_all_permissions_versions()", if_exists: true

    remove_column :cm_roles, :permissions_version if column_exists?(:cm_roles, :permissions_version)
  end
end
