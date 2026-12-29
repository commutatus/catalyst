require "rails_helper"

RSpec.describe "Required field messages", type: :system do
  include Warden::Test::Helpers

  before { login_as(FactoryBot.create(:admin_user)) }

  def submit
    wait_for_stimulus_controller(".form-page form, form[data-controller~='form-validation']", "form-validation")
    find("[data-behaviour='form_submit']", match: :first).click
  end

  it "says which field is required and saves once it is filled in" do
    visit "/catalyst/blog_categories/new"
    submit

    expect(page).to have_css(".form-field .invalid-feedback", text: "Name is required", count: 1)

    submit
    expect(page).to have_css(".invalid-feedback", count: 1)

    fill_in "blog_category_name", with: "Guides"
    submit

    expect(page).to have_text("Blog Category was created")
    expect(BlogCategory.exists?(name: "Guides")).to be(true)
  end

  it "names each blank text, select and date field, and clears a message once its field is filled in" do
    visit "/catalyst/leave_requests/new"
    submit

    ["Leave Type", "Start Date", "Reason"].each do |label|
      expect(page).to have_css(".form-field .invalid-feedback", text: "#{label} is required", count: 1)
    end

    fill_in "leave_request_reason", with: "Family visit"
    submit

    expect(page).to have_no_css(".invalid-feedback", text: "Reason is required")
    expect(page).to have_css(".invalid-feedback", text: "Leave Type is required")
  end
end
