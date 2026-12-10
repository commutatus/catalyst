require "rails_helper"

RSpec.describe "Feature onboarding", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before do
    login_as(user)
  end

  def progress
    Catalyst::OnboardingProgress.find_by(owner: user, key: "demo_forms")
  end

  it "announces the feature, runs the Driver.js tour, and records completion" do
    visit "/catalyst/constants"

    expect(page).to have_css(".ct-onboarding-badge", text: "New")
    expect(page).to have_css(".ct-onboarding-popover", text: "Introducing Demo Forms", visible: :visible)
    eventually { expect(progress.announced_at).to be_present }

    click_link "Take a quick tour"

    expect(page).to have_css(".driver-popover-title", text: "Search records")
    find(".driver-popover-next-btn").click
    expect(page).to have_css(".driver-popover-title", text: "Manage columns")

    find(".driver-popover-next-btn").click
    expect(page).to have_css(".driver-popover-title", text: "Toggle columns")
    expect(page).to have_css("#columnActionModal", visible: :visible)

    find(".driver-popover-next-btn").click
    expect(page).to have_css(".driver-popover-title", text: "Apply your layout")
    find(".driver-popover-next-btn", text: "Done").click

    eventually { expect(progress.completed_at).to be_present }
    expect(page).to have_no_css("#columnActionModal", visible: :visible)
    expect(page.current_url).not_to include("ct_tour")

    visit "/catalyst/constants"
    expect(page).to have_no_css(".ct-onboarding-badge")
  end

  it "dismisses the announcement and never shows it again" do
    visit "/catalyst/constants"

    expect(page).to have_css(".ct-onboarding-popover", visible: :visible)
    click_button "Dismiss"

    expect(page).to have_no_css(".ct-onboarding-badge")
    eventually { expect(progress.dismissed_at).to be_present }

    visit "/catalyst/constants"
    expect(page).to have_no_css(".ct-onboarding-badge")
  end

  it "replays the tour from a ?ct_tour= link once finished" do
    Catalyst::OnboardingProgress.create!(owner: user, key: "demo_forms",
      announced_at: 1.day.ago, completed_at: 1.day.ago)

    visit "/catalyst/demo_forms?ct_tour=demo_forms"

    expect(page).to have_no_css(".ct-onboarding-badge")

    expect(page).to have_css(".driver-popover-title", text: "Search records")
    find(".driver-popover-close-btn").click
    expect(page).to have_no_css(".driver-popover")
    expect(progress.completed_at).to be_present
  end

  it "runs an engine onboarding's tour from its link, opening the dialog its steps point into" do
    visit "/catalyst/ct_roles?ct_tour=manage-columns"

    expect(page).to have_css(".driver-popover-title", text: "Open column settings")
    find(".driver-popover-next-btn").click

    expect(page).to have_css("#columnActionModal", visible: :visible)
    expect(page).to have_css(".driver-popover-title", text: "Find a column")
    eventually { expect(Catalyst::OnboardingProgress.find_by(owner: user, key: "manage-columns").announced_at).to be_present }
  end

  it "does not auto-open the popover again once announced" do
    Catalyst::OnboardingProgress.create!(owner: user, key: "demo_forms", announced_at: 1.day.ago)

    visit "/catalyst/constants"

    expect(page).to have_css(".ct-onboarding-badge")
    expect(page).to have_no_css(".ct-onboarding-popover", visible: :visible)

    find(".ct-onboarding-badge").click
    expect(page).to have_css(".ct-onboarding-popover", visible: :visible)
  end
end
