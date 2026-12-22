require "rails_helper"

# The submit button on the sign-in forms switches to a loading state
# (aria-busy + aria-disabled, spinner shown) while the request is in
# flight, so the form can't be submitted twice.
RSpec.describe "Sign-in submit loading", type: :system do
  def submit_form_without_navigating
    page.execute_script(<<~JS)
      document.querySelector("form").dispatchEvent(
        new Event("submit", {bubbles: true, cancelable: true})
      );
    JS
  end

  def restore_page_from_cache
    page.execute_script(<<~JS)
      window.dispatchEvent(new Event("pageshow"));
    JS
  end

  describe "the identifier form" do
    before { visit new_user_session_path }

    it "marks the button as loading on submit" do
      expect(page).to have_no_css("#login-submit-btn[aria-busy]", visible: :all)
      expect(page).to have_no_css("#login-submit-btn .btn-spinner")

      submit_form_without_navigating

      expect(page).to have_css("#login-submit-btn[aria-busy='true'][aria-disabled='true']")
      expect(page).to have_css("#login-submit-btn .btn-spinner")
    end

    it "restores the button when the page is shown again" do
      submit_form_without_navigating
      restore_page_from_cache

      expect(page).to have_no_css("#login-submit-btn[aria-busy]", visible: :all)
      expect(page).to have_button("Continue")
    end

    it "still submits the form after the button is disabled" do
      user = FactoryBot.create(:admin_user)

      fill_in "identifier", with: user.email
      click_button "Continue"

      expect(page).to have_button("Login")
    end
  end

  describe "the credentials form" do
    before { visit sign_in_with_credentials_path(identifier: "person@example.com") }

    it "marks the Login button as loading on submit" do
      expect(page).to have_no_css("button[type='submit'][aria-busy]", visible: :all)

      submit_form_without_navigating

      expect(page).to have_css("button[type='submit'][aria-busy='true'][aria-disabled='true']")
      expect(page).to have_css("button[type='submit'] .btn-spinner")
    end
  end
end
