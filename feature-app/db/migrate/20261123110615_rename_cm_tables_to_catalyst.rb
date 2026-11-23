class RenameCmTablesToCatalyst < ActiveRecord::Migration[8.1]
  # Renamed engine columns, by their new table.
  COLUMNS = {
    ct_permissions: {cm_role_id: :ct_role_id},
    ct_roles_user_groups: {cm_role_id: :ct_role_id},
    ct_support_ticket_employees: {cm_support_ticket_id: :ct_support_ticket_id},
    ct_oauth_grants: {cm_oauth_client_id: :ct_oauth_client_id},
    ct_oauth_tokens: {cm_oauth_client_id: :ct_oauth_client_id, cm_oauth_grant_id: :ct_oauth_grant_id}
  }.freeze

  # The renames are written out one per line so `rails catalyst:install_migrations` can tell whether
  # this migration is still pending.
  def up
    rename_table :cm_comments, :ct_comments if rename?(:cm_comments, :ct_comments)
    rename_table :cm_cron_job_logs, :ct_cron_job_logs if rename?(:cm_cron_job_logs, :ct_cron_job_logs)
    rename_table :cm_cron_jobs, :ct_cron_jobs if rename?(:cm_cron_jobs, :ct_cron_jobs)
    rename_table :cm_email_logs, :ct_email_logs if rename?(:cm_email_logs, :ct_email_logs)
    rename_table :cm_index_preferences, :ct_index_preferences if rename?(:cm_index_preferences, :ct_index_preferences)
    rename_table :cm_notifiables, :ct_notifiables if rename?(:cm_notifiables, :ct_notifiables)
    rename_table :cm_oauth_clients, :ct_oauth_clients if rename?(:cm_oauth_clients, :ct_oauth_clients)
    rename_table :cm_oauth_grants, :ct_oauth_grants if rename?(:cm_oauth_grants, :ct_oauth_grants)
    rename_table :cm_oauth_tokens, :ct_oauth_tokens if rename?(:cm_oauth_tokens, :ct_oauth_tokens)
    rename_table :cm_permissions, :ct_permissions if rename?(:cm_permissions, :ct_permissions)
    rename_table :cm_platform_settings, :ct_platform_settings if rename?(:cm_platform_settings, :ct_platform_settings)
    rename_table :cm_prompts, :ct_prompts if rename?(:cm_prompts, :ct_prompts)
    rename_table :cm_roles, :ct_roles if rename?(:cm_roles, :ct_roles)
    rename_table :cm_roles_ct_user_groups, :ct_roles_user_groups if rename?(:cm_roles_ct_user_groups, :ct_roles_user_groups)
    rename_table :cm_support_ticket_employees, :ct_support_ticket_employees if rename?(:cm_support_ticket_employees, :ct_support_ticket_employees)
    rename_table :cm_support_tickets, :ct_support_tickets if rename?(:cm_support_tickets, :ct_support_tickets)
    rename_table :cm_user_mentions, :ct_user_mentions if rename?(:cm_user_mentions, :ct_user_mentions)
    rename_table :cm_webhook_events, :ct_webhook_events if rename?(:cm_webhook_events, :ct_webhook_events)

    COLUMNS.each do |table, columns|
      columns.each do |old_column, new_column|
        rename_column table, old_column, new_column if rename_column?(table, old_column, new_column)
      end
    end
    renamed_tables.each_value { |table| rename_indexes(table) }
    Catalyst::ClassNameBackfill.run(connection)
    create_compatibility_views if postgresql?
  end

  def down
    drop_compatibility_views if postgresql?
    Catalyst::ClassNameBackfill.run(connection, Catalyst::Upgrade::Names::MODELS.invert)
    COLUMNS.each do |table, columns|
      columns.each do |old_column, new_column|
        rename_column table, new_column, old_column if rename_column?(table, new_column, old_column)
      end
    end
    renamed_tables.each { |old_table, new_table| rename_table new_table, old_table if rename?(new_table, old_table) }
  end

  private

  def renamed_tables
    {
      cm_comments: :ct_comments, cm_cron_job_logs: :ct_cron_job_logs, cm_cron_jobs: :ct_cron_jobs,
      cm_email_logs: :ct_email_logs, cm_index_preferences: :ct_index_preferences, cm_notifiables: :ct_notifiables,
      cm_oauth_clients: :ct_oauth_clients, cm_oauth_grants: :ct_oauth_grants, cm_oauth_tokens: :ct_oauth_tokens,
      cm_permissions: :ct_permissions, cm_platform_settings: :ct_platform_settings, cm_prompts: :ct_prompts,
      cm_roles: :ct_roles, cm_roles_ct_user_groups: :ct_roles_user_groups,
      cm_support_ticket_employees: :ct_support_ticket_employees, cm_support_tickets: :ct_support_tickets,
      cm_user_mentions: :ct_user_mentions, cm_webhook_events: :ct_webhook_events
    }
  end

  def rename?(old_table, new_table)
    table_exists?(old_table) && !table_exists?(new_table)
  end

  def rename_column?(table, old_column, new_column)
    table_exists?(table) && column_exists?(table, old_column) && !column_exists?(table, new_column)
  end

  # rename_table only renames indexes with Rails' default names; custom ones such as
  # index_cm_permissions_on_model_action_role keep the old table name otherwise.
  def rename_indexes(table)
    return unless table_exists?(table)

    connection.indexes(table).each do |index|
      new_name = index_name_renames.reduce(index.name) { |name, (old, new)| name.gsub(/(?<![a-z])#{old}(?![a-z])/, new) }
      rename_index table, index.name, new_name if new_name != index.name && !connection.index_name_exists?(table, new_name)
    end
  end

  def index_name_renames
    (renamed_tables.to_a + COLUMNS.values.flat_map(&:to_a)).map { |old, new| [old.to_s, new.to_s] }.uniq.sort_by { |old, _| -old.length }
  end

  # Views under the old names keep servers still running the previous release working during a rolling
  # deploy. A view has no column defaults of its own, so they are copied from the table.
  def create_compatibility_views
    renamed_tables.each do |old_table, new_table|
      next if !table_exists?(new_table) || connection.view_exists?(old_table) || table_exists?(old_table)

      renamed_columns = COLUMNS.fetch(new_table, {}).invert
      columns = connection.columns(new_table)
      select_list = columns.map do |column|
        old_column = renamed_columns[column.name.to_sym]
        old_column ? "#{connection.quote_column_name(column.name)} AS #{connection.quote_column_name(old_column)}" : connection.quote_column_name(column.name)
      end
      execute "CREATE VIEW #{connection.quote_table_name(old_table)} AS SELECT #{select_list.join(", ")} FROM #{connection.quote_table_name(new_table)}"

      columns.each do |column|
        next if column.name == "id" || (column.default.nil? && column.default_function.nil?)

        default = column.default_function || connection.quote(column.default)
        view_column = renamed_columns[column.name.to_sym] || column.name
        execute "ALTER VIEW #{connection.quote_table_name(old_table)} ALTER COLUMN #{connection.quote_column_name(view_column)} SET DEFAULT #{default}"
      end
    end
  end

  def drop_compatibility_views
    renamed_tables.each_key { |old_table| execute "DROP VIEW IF EXISTS #{connection.quote_table_name(old_table)}" }
  end

  def postgresql?
    connection.adapter_name.match?(/postg/i)
  end
end
