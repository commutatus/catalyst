require "rails_helper"

RSpec.describe "Filters - UI (active_by_default)", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before { login_as(user) }

  # spec/requests/default_filters_spec.rb checks each default filter separately.
  {demo_form_default: "without filter_with", demo_form_default_filter_with: "with filter_with"}.each do |factory, description|
    it "shows the default filters and the filtered records on page load, #{description}" do
      FactoryBot.create(factory, name: "Alpha Record", status: :published, age: 25, user:, is_active: true, created_at: 1.day.ago)
      FactoryBot.create(factory, name: "Beta Record", status: :draft, age: 70, user:, is_active: false, created_at: 1.year.ago)

      visit "/catalyst/#{factory}s"

      expect(find(search_input_selector).value).to eq("Alpha")
      ["Status is Published", "Is Active is Active", "Age is 18 to 30", "Created At is"].each do |text|
        expect(page).to have_css(".filter-chip", text:)
      end
      expect(page).to have_content("Alpha Record")
      expect(page).to have_no_content("Beta Record")
    end
  end
end
