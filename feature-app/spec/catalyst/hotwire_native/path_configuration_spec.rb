require "rails_helper"

RSpec.describe Catalyst::HotwireNative::PathConfiguration do
  def link(title, icon: "fa fa-th-large", path: "/catalyst/#{title.parameterize(separator: "_")}")
    {title:, icon:, path:, children: []}
  end

  def configuration(platform, navigation: [link("Users")]) = described_class.new(platform:, navigation:).as_json

  def tabs(platform = "ios", navigation:) = configuration(platform, navigation:).dig(:settings, :tabs)

  def modal_rule(platform) = configuration(platform)[:rules].find { |rule| rule[:properties][:context] == "modal" }

  describe "tabs" do
    it "gives a short sidebar's links a tab each, and still a More tab for signing out" do
      navigation = [link("Users"), link("Jobs")]

      expect(tabs(navigation:).pluck(:title)).to eq(%w[Users Jobs More])
      expect(tabs(navigation:).first).to eq(title: "Users", path: "/catalyst/users", icon: "square.grid.2x2", image: "fa_solid_th_large")
    end

    it "keeps the first four links and sends the rest to a More tab" do
      navigation = %w[Users Jobs Holidays Roles Constants Invoices].map { |title| link(title) }

      expect(tabs(navigation:).pluck(:title)).to eq(%w[Users Jobs Holidays Roles More])
      expect(tabs(navigation:).last).to eq(title: "More", path: "/catalyst/hotwire_native/menu", icon: "ellipsis")
      expect(tabs("android", navigation:).last[:icon]).to eq("more_horiz")
    end

    it "takes a group's links in the group's place" do
      group = {title: "Leave", icon: "fa fa-calendar", children: [link("Leave Requests"), link("Holidays")]}

      expect(tabs(navigation: [link("Users"), group, link("Jobs")]).pluck(:title)).to eq(["Users", "Leave Requests", "Holidays", "Jobs", "More"])
    end

    it "leaves links to other sites to the More page" do
      navigation = [link("Docs", path: "https://docs.example.com"), link("CDN", path: "//cdn.example.com"), link("Users")]

      expect(tabs(navigation:).pluck(:title)).to eq(%w[Users More])
    end

    it "picks each platform's nearest icon for a Font Awesome icon" do
      navigation = [link("Users", icon: "fa-solid fa-users"), link("Rockets", icon: "fa-regular fa-rocket")]

      expect(tabs("ios", navigation:).pluck(:icon)).to eq(["person.2", "square.grid.2x2", "ellipsis"])
      expect(tabs("android", navigation:).pluck(:icon)).to eq(%w[group apps more_horiz])
    end

    it "names the Font Awesome image the sync generated for each icon, and leaves it out of the More tab" do
      navigation = [link("Users", icon: "fa-solid fa-users fa-fw"), link("Rockets", icon: "far fa-rocket"), link("Code", icon: "fa-brands fa-github")]

      expect(tabs("ios", navigation:).map { |tab| tab[:image] }).to eq(["fa_solid_users", "fa_regular_rocket", "fa_brands_github", nil])
      expect(tabs("android", navigation:).first[:image]).to eq("fa_solid_users")
    end

    it "lets the host app map more icons" do
      allow(Catalyst.config).to receive(:hotwire_native_icons).and_return("rocket" => {ios: "paperplane", android: "rocket_launch"})
      navigation = [link("Rockets", icon: "fa-regular fa-rocket")]

      expect(tabs("ios", navigation:).first[:icon]).to eq("paperplane")
      expect(tabs("android", navigation:).first[:icon]).to eq("rocket_launch")
    end
  end

  describe "for a signed-out caller" do
    it "has no tabs and no model paths" do
      configuration = described_class.new(platform: "ios").as_json

      expect(configuration[:settings]).to eq(tabs: [])
      expect(configuration[:rules]).to eq([{patterns: [".*"], properties: {context: "default", pull_to_refresh_enabled: true}}])
    end
  end

  describe "rules" do
    it "opens new, edit and custom form pages as modals" do
      patterns = modal_rule("ios")[:patterns]

      expect(patterns).to include("^/catalyst/demo_forms/new$", "^/catalyst/demo_forms/[^/]+/edit$",
        "^/catalyst/blog_posts/[^/]+/retitle$", "^/catalyst/ct_roles/import$")
    end

    it "matches only the form pages" do
      patterns = modal_rule("ios")[:patterns].map { |pattern| Regexp.new(pattern) }
      opens_as_modal = ->(path) { patterns.any? { |pattern| pattern.match?(path) } }

      expect(opens_as_modal.call("/catalyst/demo_forms/12/edit")).to be(true)
      expect(opens_as_modal.call("/catalyst/demo_forms/12")).to be(false)
      expect(opens_as_modal.call("/catalyst/demo_forms")).to be(false)
    end

    it "leaves out actions that are not form pages" do
      expect(modal_rule("ios")[:patterns].grep(/history|publish/)).to be_empty
    end

    it "points Android at the web fragment and the modal sheet" do
      default_rule, modal = configuration("android")[:rules]

      expect(default_rule[:properties]).to include(uri: "hotwire://fragment/web", context: "default")
      expect(modal[:properties]).to include(uri: "hotwire://fragment/web/modal/sheet")
    end
  end

  it "rejects an unknown platform" do
    expect { described_class.new(platform: "windows") }.to raise_error(ArgumentError, /windows/)
  end
end
