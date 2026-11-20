require "rails_helper"

RSpec.describe CmAdmin::PlatformSettings do
  let(:cache) { ActiveSupport::Cache::MemoryStore.new }

  before do
    allow(Rails).to receive(:cache).and_return(cache)
    CmPlatformSetting.delete_all
  end

  describe ".[]" do
    it "returns the value for a slug or symbol" do
      CmPlatformSetting.create!(name: "CT Bot Queue", value: "ai")

      expect(described_class["ct-bot-queue"]).to eq("ai")
      expect(described_class[:"ct-bot-queue"]).to eq("ai")
    end

    it "raises NotFound for an unknown slug" do
      expect { described_class["missing"] }
        .to raise_error(CmAdmin::PlatformSettings::NotFound, /Platform setting "missing" not found/)
    end

    it "returns nil for a setting that exists without a value" do
      CmPlatformSetting.create!(name: "CT Bot Model")

      expect(described_class["ct-bot-model"]).to be_nil
    end

    it "serves later reads from the cache" do
      CmPlatformSetting.create!(name: "CT Bot Queue", value: "ai")
      described_class["ct-bot-queue"]

      expect(CmPlatformSetting).not_to receive(:includes)
      expect(described_class["ct-bot-queue"]).to eq("ai")
    end

    it "returns a non-expiring blob path for file settings" do
      setting = CmPlatformSetting.create!(name: "Login Image")
      setting.file.attach(io: StringIO.new("image"), filename: "login.png", content_type: "image/png")

      expect(described_class["login-image"]).to start_with("/rails/active_storage/blobs/redirect/")
    end
  end

  describe "cache expiry" do
    it "expires when a setting is created" do
      described_class.fetch("ct-bot-queue", nil)
      CmPlatformSetting.create!(name: "CT Bot Queue", value: "ai")

      expect(described_class["ct-bot-queue"]).to eq("ai")
    end

    it "expires when a setting is updated" do
      setting = CmPlatformSetting.create!(name: "CT Bot Queue", value: "ai")
      described_class["ct-bot-queue"]
      setting.update!(value: "critical")

      expect(described_class["ct-bot-queue"]).to eq("critical")
    end

    it "expires when a setting is destroyed" do
      setting = CmPlatformSetting.create!(name: "CT Bot Queue", value: "ai")
      described_class["ct-bot-queue"]
      setting.destroy!

      expect { described_class["ct-bot-queue"] }.to raise_error(CmAdmin::PlatformSettings::NotFound)
    end

    it "expires when a file is attached" do
      setting = CmPlatformSetting.create!(name: "Login Image")
      described_class["login-image"]
      setting.update!(file: {io: StringIO.new("image"), filename: "login.png", content_type: "image/png"})

      expect(described_class["login-image"]).to be_present
    end
  end

  describe ".fetch" do
    it "falls back to the default when the value is blank" do
      CmPlatformSetting.create!(name: "CT Bot Model", value: "")

      expect(described_class.fetch("ct-bot-model", "fallback")).to eq("fallback")
      expect(described_class.fetch("ct-bot-model") { "from block" }).to eq("from block")
    end

    it "falls back to the default when the setting doesn't exist" do
      expect(described_class.fetch("missing", "fallback")).to eq("fallback")
      expect(described_class.fetch("missing", nil)).to be_nil
      expect(described_class.fetch("missing") { |slug| "no #{slug}" }).to eq("no missing")
    end

    it "raises NotFound when the setting doesn't exist and no default is given" do
      expect { described_class.fetch("missing") }.to raise_error(CmAdmin::PlatformSettings::NotFound)
    end

    it "caches a missing setting so fallbacks don't query on every read" do
      described_class.fetch("missing", "fallback")

      expect(CmPlatformSetting).not_to receive(:includes)
      expect(described_class.fetch("missing", "fallback")).to eq("fallback")
    end
  end

  it "never overrides config.x.project_settings" do
    CmPlatformSetting.create!(name: "Project Name", value: "From Database")
    described_class["project-name"]

    expect(Rails.configuration.x.project_settings.name).to eq("CM Admin - Feature Test App")
  end

  it "caches each setting under its own key" do
    CmPlatformSetting.create!(name: "CT Bot Queue", value: "ai")
    described_class["ct-bot-queue"]

    expect(cache.read("cm_admin/platform_settings/ct-bot-queue")).to eq([true, "ai"])
    expect(cache.exist?("cm_admin/platform_settings/ct-bot-model")).to be(false)
  end

  describe ".bust_cache!" do
    it "deletes only the given slugs" do
      cache.write("cm_admin/platform_settings/old", [true, "1"])
      cache.write("cm_admin/platform_settings/new", [true, "2"])
      cache.write("cm_admin/platform_settings/other", [true, "3"])

      described_class.bust_cache!("new", "old", nil)

      expect(cache.exist?("cm_admin/platform_settings/old")).to be(false)
      expect(cache.exist?("cm_admin/platform_settings/new")).to be(false)
      expect(cache.read("cm_admin/platform_settings/other")).to eq([true, "3"])
    end
  end

  it "expires the old slug when a setting is renamed" do
    setting = CmPlatformSetting.create!(name: "CT Bot Queue", value: "ai")
    described_class["ct-bot-queue"]
    setting.update!(name: "CT Bot Worker Queue")

    expect { described_class["ct-bot-queue"] }.to raise_error(CmAdmin::PlatformSettings::NotFound)
    expect(described_class["ct-bot-worker-queue"]).to eq("ai")
  end

  describe "PLATFORM_SETTINGS" do
    before { CmPlatformSetting.create!(name: "CT Bot Queue", value: "ai") }

    it "keeps working and reports a cm-admin deprecation" do
      allow(CmAdmin.deprecator).to receive(:warn)

      expect(PLATFORM_SETTINGS["ct-bot-queue"]).to eq("ai")
      expect(CmAdmin.deprecator).to have_received(:warn)
        .with(a_string_including("PLATFORM_SETTINGS is deprecated! Use CmAdmin::PlatformSettings instead."), anything)
    end

    context "when deprecations are disallowed in development" do
      around do |example|
        behavior = CmAdmin.deprecator.disallowed_behavior
        warnings = CmAdmin.deprecator.disallowed_warnings
        example.run
      ensure
        CmAdmin.deprecator.disallowed_behavior = behavior
        CmAdmin.deprecator.disallowed_warnings = warnings
      end

      it "raises in development" do
        CmAdmin.disallow_deprecations_in_development(ActiveSupport::EnvironmentInquirer.new("development"))

        expect { PLATFORM_SETTINGS["ct-bot-queue"] }.to raise_error(ActiveSupport::DeprecationException, /PLATFORM_SETTINGS/)
      end

      %w[staging production].each do |env|
        it "keeps working in #{env}" do
          CmAdmin.deprecator.silenced = true
          CmAdmin.disallow_deprecations_in_development(ActiveSupport::EnvironmentInquirer.new(env))

          expect(PLATFORM_SETTINGS["ct-bot-queue"]).to eq("ai")
        ensure
          CmAdmin.deprecator.silenced = false
        end
      end
    end

    it "is registered with the app's deprecators" do
      expect(Rails.application.deprecators[:cm_admin]).to be(CmAdmin.deprecator)
    end
  end
end
