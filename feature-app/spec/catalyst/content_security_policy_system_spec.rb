require "rails_helper"

# Blocked scripts and requests show up in the browser's log, so this enforces the policy and reads it.
RSpec.describe "Enforced Content-Security-Policy", type: :system do
  include Warden::Test::Helpers

  before { allow(Catalyst.config).to receive(:content_security_policy_mode).and_return(:enforce) }

  # The Font Awesome kit adds its icons as inline scripts without a nonce, so it can't run yet.
  def violations
    page.driver.browser.logs.get(:browser).map(&:message)
      .select { |message| message.include?("Content Security Policy") }
      .reject { |message| message.start_with?("https://kit.fontawesome.com/") }
  end

  it "blocks nothing of Catalyst's own" do
    visit "/users/sign_in"
    expect(page).to have_css("form")
    expect(violations).to be_empty

    login_as(FactoryBot.create(:admin_user))
    %w[/catalyst/demo_forms /catalyst/demo_forms/new /catalyst/jobs/new].each do |path|
      visit path
      expect(page).to have_css(".catalyst")
      expect(page.evaluate_async_script("import('catalyst/application').then(() => arguments[0](typeof window.catalystConfig))")).to eq("object")
      expect(violations).to be_empty
    end
  end

  it "keeps working after a Turbo visit" do
    login_as(FactoryBot.create(:admin_user))
    visit "/catalyst/demo_forms"
    page.evaluate_async_script("import('catalyst/application').then(() => arguments[0]())")
    page.execute_script("window.samePage = true; Turbo.visit('/catalyst/jobs/new')")

    expect(page).to have_css("#new_job")
    expect(page.evaluate_script("window.samePage")).to be(true)
    expect(violations).to be_empty
  end
end
