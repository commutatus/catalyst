class AddReferencesIndexToCtEmailLogs < ActiveRecord::Migration[8.0]
  def up
    return unless table_exists?(:ct_email_logs)
    return if index_exists?(:ct_email_logs, :references)

    add_index :ct_email_logs, :references
  end

  def down
    return unless table_exists?(:ct_email_logs)

    remove_index :ct_email_logs, :references, if_exists: true
  end
end
