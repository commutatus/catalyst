require "rails_helper"

RSpec.describe Catalyst::UI::OnboardingEntry::Component do
  let(:definition) do
    Catalyst::Onboarding::Definition.new(:spec, {"title" => "Spec Feature", "description" => "What it does.",
      "path" => "/x", "steps" => [{"title" => "Look here", "target" => "#here"}]})
  end

  it "wraps the link with the announcement controller" do
    render_inline(described_class.new(definition:)) { "Link" }

    entry = page.find(".ct-onboarding-entry[data-controller='onboarding-announcement']", text: "Link")
    expect(entry["data-onboarding-announcement-key-value"]).to eq("spec")
    expect(entry["data-onboarding-announcement-announced-value"]).to eq("false")
  end

  it "has a popover to dismiss the announcement or take the tour" do
    render_inline(described_class.new(definition:, announced: true))

    popover = page.find(".ct-onboarding-popover", visible: :all)
    expect(popover).to have_text("Spec Feature")
    expect(popover).to have_css("button[data-action='onboarding-announcement#dismiss']", text: "Dismiss", visible: :all)
    expect(popover).to have_link("Take a quick tour", href: "/x?ct_tour=spec", visible: :all)
    expect(page.find(".ct-onboarding-entry")["data-onboarding-announcement-announced-value"]).to eq("true")
  end
end
