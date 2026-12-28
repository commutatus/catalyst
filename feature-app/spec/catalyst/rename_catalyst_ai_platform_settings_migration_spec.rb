require "rails_helper"
require Rails.root.join("db/migrate/20261228100000_rename_catalyst_ai_platform_settings.rb")

RSpec.describe RenameCatalystAiPlatformSettings do
  def migrate(direction = :up)
    ActiveRecord::Migration.suppress_messages { described_class.new.public_send(direction) }
  end

  def create_setting(name, value, **) = Catalyst::PlatformSetting.create!(name:, value:, **)

  def pending_migrations
    Catalyst::Upgrade::MigrationChecker.pending_migrations(migrate_dir: Rails.root.join("does-not-exist"), strict: true)
  end

  it "renames the settings, keeps their values and can be reverted" do
    model = create_setting("CT Bot Model", "local-model", description: "The name used by the CT Bot Endpoint.")
    queue = create_setting("CT Bot Queue", "ai", description: "Our queue")
    migrate

    expect(model.reload).to have_attributes(name: "Catalyst AI Model", slug: "catalyst-ai-model", value: "local-model")
    expect(model.description).to include("CATALYST_AI_ENDPOINT")
    expect(queue.reload).to have_attributes(slug: "catalyst-ai-queue", value: "ai", description: "Our queue")

    migrate(:down)
    expect(model.reload).to have_attributes(name: "CT Bot Model", slug: "ct-bot-model")
  end

  it "clears a cached miss for the new name" do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    create_setting("CT Bot Model", "local-model")
    expect(Catalyst::PlatformSettings.fetch("catalyst-ai-model", nil)).to be_nil
    migrate

    expect(Catalyst::PlatformSettings.fetch("catalyst-ai-model", nil)).to eq("local-model")
  end

  it "keeps the old value when the new setting only has its default" do
    create_setting("CT Bot Model", "local-model")
    create_setting("CT Bot Queue", "ai")
    Catalyst::PlatformSetting.add_ct_default_settings
    expect(pending_migrations).to include("rename_catalyst_ai_platform_settings")
    migrate

    expect(Catalyst::PlatformSetting.where(slug: %w[catalyst-ai-model catalyst-ai-queue]).pluck(:value)).to match_array(%w[local-model ai])
    expect(Catalyst::PlatformSetting.where("slug LIKE 'ct-bot-%'")).to be_empty
  end

  it "leaves both settings alone when the new one has its own value" do
    old = create_setting("CT Bot Model", "old")
    new = create_setting("Catalyst AI Model", "new")
    migrate

    expect([old, new].map { |setting| setting.reload.value }).to eq(%w[old new])
  end

  it "removes a blank endpoint setting and keeps one in use" do
    create_setting("CT Bot Endpoint", "")
    migrate
    expect(Catalyst::PlatformSetting.find_by(slug: "ct-bot-endpoint")).to be_nil

    endpoint = create_setting("CT Bot Endpoint", "https://llm.example.com/v1")
    migrate
    expect(endpoint.reload).to have_attributes(value: "https://llm.example.com/v1", description: /CATALYST_AI_ENDPOINT/)
  end

  it "is offered to apps that still have an old setting" do
    expect(pending_migrations).not_to include("rename_catalyst_ai_platform_settings")

    create_setting("CT Bot Queue", "ai")
    expect(pending_migrations).to include("rename_catalyst_ai_platform_settings")

    migrate
    expect(pending_migrations).not_to include("rename_catalyst_ai_platform_settings")
  end
end
