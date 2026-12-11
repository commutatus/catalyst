require "rails_helper"

RSpec.describe Catalyst::Onboarding do
  def definition(source: :app, **data)
    Catalyst::Onboarding::Definition.new(:spec, {"path" => "/x", "steps" => [{"title" => "Look", "target" => "#here"}]}.merge(data), source:)
  end

  describe Catalyst::Onboarding::Definition do
    it "reads an onboarding.yml, with a title and category by default" do
      expect(definition).to have_attributes(key: "spec", title: "Spec", category: "General", path: "/x")
      expect(definition.steps).to eq([{title: "Look", target: "#here"}])
    end

    it "rejects a missing path, a step without a target, no steps and unknown keys" do
      expect { definition("path" => nil) }.to raise_error(Catalyst::Error, /`path` is missing/)
      expect { definition("steps" => [{"title" => "Look"}]) }.to raise_error(Catalyst::Error, /title and a target/)
      expect { definition("steps" => []) }.to raise_error(Catalyst::Error, /at least one step/)
      expect { definition("announce" => true) }.to raise_error(Catalyst::Error, /unknown keys announce/)
    end

    it "builds the tour link from a route helper or a literal path" do
      expect(definition("path" => "ct_index_demo_form_path").tour_path).to eq("/catalyst/demo_forms?ct_tour=spec")
      expect(definition("path" => "/reports?tab=all").tour_path).to eq("/reports?tab=all&ct_tour=spec")
    end

    it "hides a tour whose page no route can serve" do
      tour = definition("path" => "ct_index_demo_form_path")
      allow(tour).to receive(:resolved_path).and_return("/catalyst/no-such-page")

      expect(tour.permitted?).to be(false)
    end

    it "announces app tours until finished, and never engine tours" do
      expect(definition.announce_to?(nil)).to be(true)
      expect(definition.announce_to?(Catalyst::OnboardingProgress.new(completed_at: Time.current))).to be(false)
      expect(definition.announce_to?(Catalyst::OnboardingProgress.new(dismissed_at: Time.current))).to be(false)
      expect(definition(source: :engine).announce_to?(nil)).to be(false)
    end
  end

  it "includes the engine's tours and the app's, hiding those whose page the app doesn't have" do
    expect(described_class.all.keys).to include("cron-jobs", "manage-columns", "demo_forms")
    expect(described_class.definitions.keys).to include("scheduled-queries")
    expect(described_class.all.keys).not_to include("scheduled-queries")
  end

  describe "the engine's tours", type: :request do
    before { catalyst_sign_in }

    described_class.engine_definitions.each_value do |definition|
      it "#{definition.key} is a kebab-case folder whose steps are all on its page" do
        expect(definition.key).to match(/\A[a-z0-9]+(-[a-z0-9]+)*\z/)
        skip "this app doesn't have its page" unless definition.available?

        catalyst_request(:get, definition.resolved_path)
        page = Nokogiri::HTML5(response.body)
        expect(definition.steps.reject { |step| page.at_css(step[:target]) }.pluck(:title)).to be_empty
      end
    end
  end
end
