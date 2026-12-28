require "rails_helper"
require Rails.root.join("db/migrate/20261228230000_rename_ct_bot_endpoint_platform_setting.rb")

RSpec.describe RenameCtBotEndpointPlatformSetting do
  let(:url) { "https://llm.example.com/v1" }

  def migrate(direction = :up)
    ActiveRecord::Migration.suppress_messages { described_class.new.public_send(direction) }
  end

  def create_setting(name, value, **) = Catalyst::PlatformSetting.create!(name:, value:, **)

  def pending_migrations
    Catalyst::Upgrade::MigrationChecker.pending_migrations(migrate_dir: Rails.root.join("does-not-exist"), strict: true)
  end

  it "renames the setting, keeps its URL and can be reverted" do
    endpoint = create_setting("CT Bot Endpoint", url, description: "No longer used.")
    expect(pending_migrations).to include("rename_ct_bot_endpoint_platform_setting")
    migrate

    expect(endpoint.reload).to have_attributes(name: "Catalyst AI Endpoint", slug: "catalyst-ai-endpoint", value: url,
      description: /Leave blank to use OpenRouter/)
    expect(pending_migrations).not_to include("rename_ct_bot_endpoint_platform_setting")

    migrate(:down)
    expect(endpoint.reload).to have_attributes(name: "CT Bot Endpoint", slug: "ct-bot-endpoint", value: url)
  end

  it "keeps the old URL when the new setting is blank" do
    create_setting("CT Bot Endpoint", url)
    create_setting("Catalyst AI Endpoint", "")
    migrate

    expect(Catalyst::PlatformSetting.where("slug LIKE '%-endpoint'").pluck(:slug, :value)).to eq([["catalyst-ai-endpoint", url]])
  end

  it "leaves both settings alone when the new one has its own URL" do
    old = create_setting("CT Bot Endpoint", url)
    new = create_setting("Catalyst AI Endpoint", "https://other.example.com/v1")
    migrate

    expect([old, new].map { |setting| setting.reload.value }).to eq([url, "https://other.example.com/v1"])
  end
end
