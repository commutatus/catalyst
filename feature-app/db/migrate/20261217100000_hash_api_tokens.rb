class HashApiTokens < ActiveRecord::Migration[8.1]
  def up
    add_column :api_tokens, :token_digest, :string unless column_exists?(:api_tokens, :token_digest)
    add_column :api_tokens, :token_prefix, :string unless column_exists?(:api_tokens, :token_prefix)

    if column_exists?(:api_tokens, :token)
      hash_tokens
      scrub_versions
      remove_column :api_tokens, :token
    end

    add_index :api_tokens, :token_digest, unique: true, if_not_exists: true
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Hashed API tokens can't be turned back into plain text"
  end

  private

  # Matches Catalyst::ApiToken.digest, so existing tokens keep working. If several rows hold the same token,
  # only the one valid for longest keeps it.
  def hash_tokens
    execute <<~SQL
      UPDATE api_tokens
      SET token_digest = encode(sha256(convert_to(token, 'UTF8')), 'hex'),
          token_prefix = left(token, least(8, length(token) / 4))
      WHERE token <> '' AND id IN (SELECT DISTINCT ON (token) id FROM api_tokens ORDER BY token, expires_at DESC NULLS FIRST, id)
    SQL
  end

  # PaperTrail copied each token into the version history.
  def scrub_versions
    return unless table_exists?(:versions)

    connection.columns(:versions).select { |column| %w[object object_changes].include?(column.name) }.each do |column|
      execute <<~SQL
        UPDATE versions
        SET #{column.name} = replace(versions.#{column.name}::text, api_tokens.token, '[FILTERED]')::#{column.sql_type}
        FROM api_tokens
        WHERE versions.item_type IN ('Catalyst::ApiToken', 'ApiToken')
          AND versions.item_id::text = api_tokens.id::text
          AND api_tokens.token <> ''
          AND versions.#{column.name} IS NOT NULL
      SQL
    end
  end
end
