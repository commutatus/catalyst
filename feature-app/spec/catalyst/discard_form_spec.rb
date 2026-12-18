require "rails_helper"

RSpec.describe "Discarding a form", type: :system do
  include Warden::Test::Helpers

  let(:script_url) { "javascript:void(document.body.setAttribute('data-pwned',document.domain))" }

  before { login_as(FactoryBot.create(:admin_user)) }

  def discard
    click_button "Discard"
    expect(page).to have_current_path("/catalyst/demo_forms")
    expect(page).to have_no_css("body[data-pwned]")
  end

  it "doesn't run a script from the link's referrer" do
    visit "/catalyst/demo_forms"
    visit "/catalyst/demo_forms/new?#{{referrer: script_url}.to_query}"

    discard
  end

  it "doesn't follow a script or outside URL placed in the form" do
    [script_url, "https://evil.example/"].each do |url|
      visit "/catalyst/demo_forms"
      visit "/catalyst/demo_forms/new?referrer=/catalyst/users"
      page.execute_script("document.querySelector('input[name=referrer]').value = arguments[0]; document.querySelector('input[name=referrer]').defaultValue = arguments[0]", url)

      discard
    end
  end

  it "returns to an in-app referrer" do
    visit "/catalyst/demo_forms/new?referrer=/catalyst/users"
    click_button "Discard"

    expect(page).to have_current_path("/catalyst/users")
  end
end
