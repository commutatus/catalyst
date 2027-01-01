class RenameCtBotEndpointPlatformSetting < ActiveRecord::Migration[8.0]
  def up
    return unless table_exists?(:ct_platform_settings)

    rename_platform_setting "CT Bot Endpoint", "Catalyst AI Endpoint"
    execute <<~SQL.squish
      UPDATE ct_platform_settings
      SET description = 'The base URL of an OpenAI-compatible API to use for Catalyst AI replies instead of OpenRouter (e.g. https://llm.example.com/v1). The CATALYST_AI_API_KEY key is sent to it. Leave blank to use OpenRouter.'
      WHERE slug = 'catalyst-ai-endpoint'
    SQL
  end

  def down
    return unless table_exists?(:ct_platform_settings)

    rename_platform_setting "Catalyst AI Endpoint", "CT Bot Endpoint"
  end

  private

  # Default settings created before this migration already use the new name, so a blank one gives way to the old value.
  def rename_platform_setting(from, to)
    execute <<~SQL.squish
      DELETE FROM ct_platform_settings
      WHERE slug = #{quote(to.parameterize)} AND COALESCE(value, '') = ''
        AND EXISTS (SELECT 1 FROM ct_platform_settings WHERE slug = #{quote(from.parameterize)})
    SQL
    execute <<~SQL.squish
      UPDATE ct_platform_settings SET name = #{quote(to)}, slug = #{quote(to.parameterize)}
      WHERE slug = #{quote(from.parameterize)}
        AND NOT EXISTS (SELECT 1 FROM ct_platform_settings WHERE name = #{quote(to)} OR slug = #{quote(to.parameterize)})
    SQL
    Catalyst::PlatformSettings.bust_cache!(from.parameterize, to.parameterize)
  end
end
