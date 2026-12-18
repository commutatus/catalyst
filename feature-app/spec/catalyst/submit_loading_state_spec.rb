require "rails_helper"

RSpec.describe "Submit button loading state", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:currency) { FactoryBot.create(:constant, :currency, name: "USD") }
  let!(:demo_form) { FactoryBot.create(:demo_form, name: "Test Form", age: 28, currency_id: currency.id, user_id: user.id) }

  before { login_as(user) }

  def open_quick_edit_modal
    visit "/catalyst/demo_forms"
    form_row = all("tbody tr").find { |row| row.text.include?("Test Form") }
    form_row.hover
    form_row.find(".btn-ghost[data-bs-toggle='menu']").click
    find(".popup-option", text: "Quick Edit", match: :first).click
    expect(page).to have_css(".dialog-footer [data-behaviour='custom_form_submit']")
  end

  def open_blog_category_drawer
    visit "/catalyst/blog_posts/new"
    find(".drawer-btn", text: "New Blog Category").click
    expect(page).to have_selector("dialog.drawer form")
  end

  def drawer_submit_state
    page.evaluate_script(<<~JS)
      (() => {
        const button = document.querySelector('dialog.drawer [data-behaviour="form_submit"]');
        return { busy: button.getAttribute("aria-busy"), ariaDisabled: button.getAttribute("aria-disabled") };
      })()
    JS
  end

  describe "custom action modal" do
    it "marks the submit button busy while the request is in flight and resets it on turbo:submit-end" do
      open_quick_edit_modal

      page.execute_script(<<~JS)
        window.busyDuringRequest = null;
        document.addEventListener("turbo:before-fetch-response", () => {
          const button = document.querySelector('.dialog-footer [data-behaviour="custom_form_submit"]');
          window.busyDuringRequest = {
            busy: button.getAttribute("aria-busy"),
            ariaDisabled: button.getAttribute("aria-disabled"),
            spinnerVisible: getComputedStyle(button.querySelector(".btn-spinner")).display !== "none"
          };
        }, { once: true });
        window.stateAfterSubmitEnd = null;
        document.addEventListener("turbo:submit-end", () => {
          const button = document.querySelector('.dialog-footer [data-behaviour="custom_form_submit"]');
          window.stateAfterSubmitEnd = { busy: button.getAttribute("aria-busy"), ariaDisabled: button.getAttribute("aria-disabled") };
        }, { once: true });
      JS

      fill_in "demo_form_name", with: "Renamed Form"
      find(".dialog-footer [data-behaviour='custom_form_submit']").click

      eventually do
        expect(page.evaluate_script("window.busyDuringRequest")).to eq(
          "busy" => "true", "ariaDisabled" => "true", "spinnerVisible" => true
        )
      end
      eventually { expect(page.evaluate_script("window.stateAfterSubmitEnd")).to eq("busy" => nil, "ariaDisabled" => nil) }
      expect(demo_form.reload.name).to eq("Renamed Form")
    end

    it "ignores a second submit (e.g. Enter in a field) while one is in flight" do
      open_quick_edit_modal

      page.execute_script(<<~JS)
        window.allowedSubmits = 0;
        window.busyAtSecondSubmit = null;
        document.addEventListener("submit", (event) => {
          if (event.target.closest(".dialog-body") && !event.defaultPrevented) window.allowedSubmits += 1;
        });
        document.addEventListener("turbo:submit-start", (event) => {
          if (!event.target.closest(".dialog-body") || window.busyAtSecondSubmit) return;
          const button = document.querySelector('.dialog-footer [data-behaviour="custom_form_submit"]');
          window.busyAtSecondSubmit = button.getAttribute("aria-busy");
          // The browser ignores requestSubmit() while the first submit event is still dispatching.
          setTimeout(() => event.target.requestSubmit());
        });
      JS

      fill_in "demo_form_name", with: "Submitted Once"
      find(".dialog-footer [data-behaviour='custom_form_submit']").click

      eventually { expect(demo_form.reload.name).to eq("Submitted Once") }
      expect(page.evaluate_script("window.busyAtSecondSubmit")).to eq("true")
      expect(page.evaluate_script("window.allowedSubmits")).to eq(1)
    end
  end

  describe "drawer form" do
    it "leaves the button idle when client-side validation fails" do
      open_blog_category_drawer

      within("dialog.drawer") { click_button "Submit" }

      expect(page).to have_css("dialog.drawer .is-invalid")
      expect(drawer_submit_state).to eq("busy" => nil, "ariaDisabled" => nil)
      expect(BlogCategory.count).to eq(0)
    end

    it "clears the busy state when the server rejects the submission" do
      open_blog_category_drawer
      page.execute_script('document.querySelectorAll("dialog.drawer .required").forEach((el) => el.classList.remove("required"))')

      within("dialog.drawer") { click_button "Submit" }

      expect(page).to have_selector("dialog.drawer[open]")
      eventually { expect(drawer_submit_state).to eq("busy" => nil, "ariaDisabled" => nil) }
      expect(BlogCategory.count).to eq(0)
      expect(page).to have_css("dialog.drawer [data-behaviour='form_submit']:not([aria-disabled])")
    end
  end
end
