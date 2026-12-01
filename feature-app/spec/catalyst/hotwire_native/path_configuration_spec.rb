require "rails_helper"

RSpec.describe Catalyst::HotwireNative::PathConfiguration do
  def configuration(platform) = described_class.new(platform:).as_json

  def modal_rule(platform) = configuration(platform)[:rules].find { |rule| rule[:properties][:context] == "modal" }

  describe "tabs" do
    it "lists the models with a mobile_tab, positioned ones first" do
      tabs = configuration("ios").dig(:settings, :tabs)

      expect(tabs.pluck(:title)).to eq(["Demo Forms", "Leave Requests", "Blog Posts", "Users"])
      expect(tabs.first).to eq(title: "Demo Forms", path: "/cm_admin/demo_forms", icon: "doc.text")
    end

    it "uses each platform's own icon" do
      expect(configuration("android").dig(:settings, :tabs).first[:icon]).to eq("description")
    end

    it "falls back to a default icon when none is given for the platform" do
      tab = Catalyst::Models::MobileTab.new(ios_icon: "person")

      expect(tab.icon(:android)).to eq("apps")
    end
  end

  describe "rules" do
    it "opens new, edit and custom form pages as modals" do
      patterns = modal_rule("ios")[:patterns]

      expect(patterns).to include("^/cm_admin/demo_forms/new$", "^/cm_admin/demo_forms/[^/]+/edit$",
        "^/cm_admin/blog_posts/[^/]+/retitle$", "^/cm_admin/catalyst_roles/import$")
    end

    it "matches only the form pages" do
      patterns = modal_rule("ios")[:patterns].map { |pattern| Regexp.new(pattern) }
      opens_as_modal = ->(path) { patterns.any? { |pattern| pattern.match?(path) } }

      expect(opens_as_modal.call("/cm_admin/demo_forms/12/edit")).to be(true)
      expect(opens_as_modal.call("/cm_admin/demo_forms/12")).to be(false)
      expect(opens_as_modal.call("/cm_admin/demo_forms")).to be(false)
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
