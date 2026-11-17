require "rails_helper"

RSpec.describe "Form submit buttons", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before { login_as(user) }

  it "keeps the buttons in place while the form is submitting" do
    visit "/cm_admin/users/#{user.id}/edit"
    discard_left = "document.querySelector('.form-submit-button-container .discard-form').getBoundingClientRect().left"
    expect(page).to have_button("Discard")
    submit_left = "document.querySelector('.form-submit-button-container > .btn-group').getBoundingClientRect().left"
    left_before = page.evaluate_script(discard_left)
    submit_left_before = page.evaluate_script(submit_left)

    # Keep the page from navigating away, so the submitting state stays on screen.
    page.execute_script("HTMLFormElement.prototype.submit = () => {}")
    within(".form-submit-button-container") { find("button[data-commit-action='submit']").click }

    expect(page).to have_button("Submitting...", disabled: true)
    submitting_left = "document.querySelector('[data-behaviour=\"form_submit_spinner\"]').getBoundingClientRect().left"
    expect(page.evaluate_script(submitting_left)).to be_within(0.5).of(submit_left_before)
    expect(page.evaluate_script(discard_left)).to be_within(0.5).of(left_before)
  end
end
