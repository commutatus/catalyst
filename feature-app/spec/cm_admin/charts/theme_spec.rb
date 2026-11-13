require "rails_helper"

RSpec.describe CmAdmin::Charts::Theme do
  before { described_class.reset! }
  after { described_class.reset! }

  it "returns nothing when no theme is named" do
    expect(described_class.find(nil)).to be_nil
    expect(described_class.find("")).to be_nil
  end

  describe ".name_for" do
    it "falls back to the default theme, and means no theme for false" do
      expect(described_class.name_for(nil)).to eq("cm_admin")
      expect(described_class.name_for(false)).to be_nil
      expect(described_class.name_for(:vintage)).to eq("vintage")
    end
  end

  it "loads a bundled theme by name" do
    expect(described_class.find(:vintage)).to include("backgroundColor" => "#fef8ef", "color" => include("#d87c7c"))
  end

  it "lists the available themes" do
    expect(described_class.names).to include("cm_admin", "vintage")
  end

  it "ships a default theme in the admin's brand and Bootstrap colours" do
    theme = described_class.find(described_class::DEFAULT)

    expect(theme["color"].first(5)).to eq(%w[#6554e0 #30c39e #ffc845 #2f80ed #f83636])
    expect(theme["backgroundColor"]).to eq("transparent")
    expect(theme.dig("textStyle", "fontFamily")).to include("Open Sans")
  end

  it "raises for an unknown theme, naming the ones that exist" do
    expect { described_class.find("nope") }.to raise_error(ArgumentError, /Unknown chart theme "nope".*cm_admin, vintage/)
  end

  it "does not read files outside the theme directories" do
    expect { described_class.find("../database") }.to raise_error(ArgumentError, /Unknown chart theme/)
  end

  it "prefers a host app theme over a bundled one of the same name" do
    Dir.mktmpdir do |dir|
      host_themes = Pathname(dir).join(described_class::HOST_DIRECTORY)
      host_themes.mkpath
      host_themes.join("vintage.json").write({color: ["#000000"]}.to_json)
      allow(Rails).to receive(:root).and_return(Pathname(dir))

      expect(described_class.find("vintage")).to eq("color" => ["#000000"])
    end
  end
end
