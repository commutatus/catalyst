class RenameCatalystAiPlatformSettings < ActiveRecord::Migration[8.0]
  def up
    return unless table_exists?(:ct_platform_settings)

    rename_platform_setting "CT Bot Greeting", "Catalyst AI Greeting", default: "Hi! How can I help you today?"
    rename_platform_setting "CT Bot Model", "Catalyst AI Model"
    rename_platform_setting "CT Bot Queue", "Catalyst AI Queue", default: "default"
    rename_platform_setting "CT Bot Transcription Model", "Catalyst AI Transcription Model"
    update_model_description
    retire_endpoint_setting
  end

  def down
    return unless table_exists?(:ct_platform_settings)

    rename_platform_setting "Catalyst AI Greeting", "CT Bot Greeting"
    rename_platform_setting "Catalyst AI Model", "CT Bot Model"
    rename_platform_setting "Catalyst AI Queue", "CT Bot Queue"
    rename_platform_setting "Catalyst AI Transcription Model", "CT Bot Transcription Model"
  end

  private

  # Default settings created before this migration already use the new name, so an unchanged one gives way to the old value.
  def rename_platform_setting(from, to, default: "")
    execute <<~SQL.squish
      DELETE FROM ct_platform_settings
      WHERE slug = #{quote(to.parameterize)} AND COALESCE(value, '') IN ('', #{quote(default)})
        AND EXISTS (SELECT 1 FROM ct_platform_settings WHERE slug = #{quote(from.parameterize)})
    SQL
    execute <<~SQL.squish
      UPDATE ct_platform_settings SET name = #{quote(to)}, slug = #{quote(to.parameterize)}
      WHERE slug = #{quote(from.parameterize)}
        AND NOT EXISTS (SELECT 1 FROM ct_platform_settings WHERE name = #{quote(to)} OR slug = #{quote(to.parameterize)})
    SQL
    Catalyst::PlatformSettings.bust_cache!(from.parameterize, to.parameterize)
  end

  def update_model_description
    description = "The model ID used by Catalyst AI: an OpenRouter ID (e.g. openai/gpt-5.6), or the name used by the " \
      "API set in CATALYST_AI_ENDPOINT. Leave blank for the default OpenRouter model."
    execute <<~SQL.squish
      UPDATE ct_platform_settings SET description = #{quote(description)}
      WHERE slug = 'catalyst-ai-model' AND description LIKE '%CT Bot%'
    SQL
  end

  # A URL in use is kept, so it can still be copied to CATALYST_AI_ENDPOINT.
  def retire_endpoint_setting
    execute "DELETE FROM ct_platform_settings WHERE slug = 'ct-bot-endpoint' AND COALESCE(value, '') = ''"
    execute <<~SQL.squish
      UPDATE ct_platform_settings
      SET description = 'No longer used. Set CATALYST_AI_ENDPOINT or the catalyst_ai.endpoint credential to this URL instead.'
      WHERE slug = 'ct-bot-endpoint'
    SQL
  end
end
