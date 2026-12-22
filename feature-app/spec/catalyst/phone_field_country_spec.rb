require "rails_helper"

RSpec.describe "Default country in phone fields", type: :system do
  include Catalyst::Testing::Helpers

  around do |example|
    original = Catalyst.config.default_phone_country
    Catalyst.config.default_phone_country = "in"
    example.run
  ensure
    Catalyst.config.default_phone_country = original
  end

  it "comes from the config, without looking up the visitor's IP address" do
    catalyst_sign_in
    visit "/catalyst/demo_forms/#{FactoryBot.create(:demo_form, phone: nil).id}/edit"
    navigate_to_progressive_field("phone")

    expect(page).to have_css(".iti__in", visible: :all)
    requests = page.evaluate_script("performance.getEntriesByType('resource').map((entry) => entry.name)")
    expect(requests).not_to include(a_string_including("ipapi.co"))
  end
end
