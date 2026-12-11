require "rails_helper"

RSpec.describe "Onboarding sidebar", type: :request do
  let(:user) { catalyst_sign_in }

  before { user }

  def visit_demo_forms
    catalyst_request(:get, "/catalyst/demo_forms")
    follow_redirect! while response.redirect?
    response.body
  end

  def create_progress(**attributes)
    Catalyst::OnboardingProgress.create!(owner: user, key: "demo_forms", **attributes)
  end

  it "renders the New badge and announcement popover on the matching sidebar item" do
    body = visit_demo_forms

    badge = Nokogiri::HTML5(body).at_css(".ct-onboarding-badge")
    expect(badge["data-action"]).to eq("click->onboarding-announcement#toggle")
    expect(badge.text).to include("New")
    expect(body).to include('data-onboarding-announcement-key-value="demo_forms"')
    expect(body).to include("Introducing Demo Forms")
    expect(body).to include('href="/catalyst/demo_forms?ct_tour=demo_forms"')
  end

  it "marks the entry announced once an announcement was recorded" do
    create_progress(announced_at: 1.day.ago)

    expect(visit_demo_forms).to include('data-onboarding-announcement-announced-value="true"')
  end

  it "drops the badge and popover once the onboarding is completed" do
    create_progress(completed_at: 1.day.ago)

    body = visit_demo_forms
    expect(body).not_to include("ct-onboarding-badge")
    expect(body).not_to include("ct-onboarding-popover")
  end

  it "drops the badge once the onboarding is dismissed" do
    create_progress(dismissed_at: 1.day.ago)

    body = visit_demo_forms
    expect(body).not_to include("ct-onboarding-badge")
  end

  it "gives an engine onboarding no badge or popover" do
    engine = Catalyst::Onboarding::Definition.new(:demo_forms,
      {"path" => "ct_index_demo_form_path", "steps" => [{"title" => "Look", "target" => "#here"}]}, source: :engine)
    allow(Catalyst::Onboarding).to receive(:all).and_return("demo_forms" => engine)

    body = visit_demo_forms
    expect(body).not_to include("ct-onboarding-badge")
    expect(body).not_to include("ct-onboarding-popover")
  end

  it "puts the tour's steps on a page opened with ?ct_tour" do
    catalyst_request(:get, "/catalyst/demo_forms?ct_tour=demo_forms")

    tour = Nokogiri::HTML5(response.body).at_css(".ct-onboarding-tour[data-controller='onboarding-tour'][hidden]")
    expect(tour["data-onboarding-tour-key-value"]).to eq("demo_forms")
    expect(JSON.parse(tour["data-onboarding-tour-steps-value"]).first).to include("title" => "Search records")
  end
end
