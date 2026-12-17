require "rails_helper"

RSpec.describe "DemoForm Bulk Actions", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, :draft, name: "Broken Form", age: 25, user:) }

  before { login_as(user) }

  it "runs grouped bulk actions only on selected rows" do
    unselected = FactoryBot.create(:demo_form, :draft, user:)
    visit "/catalyst/demo_forms"

    find("input[data-behaviour='bulk-action-checkbox'][data-ar-object-id='#{demo_form.id}']").check
    find(".bulk-action-bar [data-bs-toggle='menu']").click
    within(".bulk-action-bar") do
      expect(page).to have_css(".menu-header", text: "Bulk workflow")
      find(".bulk-action-item", text: "Approve", exact_text: true).click
    end
    wait_for_open_dialog
    within("dialog[open]") { click_button "Approve" }

    eventually { expect(demo_form.reload).to be_published }
    expect(unselected.reload).to be_draft
  end

  it "shows the error alert inside the bulk form modal when a record fails" do
    demo_form.update_column(:name, nil)
    visit "/catalyst/demo_forms"

    first('input[data-behaviour="bulk-action-checkbox"]').check
    find(".bulk-action-bar [data-bs-toggle='menu']").click
    find(".bulk-action-item", text: "Update Status").click
    wait_for_open_dialog

    within("dialog[open]") do
      select_combobox_option "Published", "input[name='demo_form[status]']"
    end
    click_button "Submit"

    eventually do
      expect(page).to have_css(".modal-alerts .alert", wait: 0)
    end
    expect(page).to have_text("unsuccessful")
  end

  describe "button display type" do
    it "shows the error alert in the page alerts region when a record fails" do
      demo_form.update_column(:name, nil)
      visit "/catalyst/demo_forms"

      first('input[data-behaviour="bulk-action-checkbox"]').check
      find(".bulk-action-bar [data-bs-toggle='menu']").click
      find(".bulk-action-item", text: "Bulk Publish with Banner").click

      eventually do
        expect(page).to have_css("[data-behaviour='action-alerts-container'] .alert", wait: 0)
      end
      expect(page).to have_text("unsuccessful")
    end

    it "shows the banner after the redirect when all records succeed" do
      visit "/catalyst/demo_forms"

      first('input[data-behaviour="bulk-action-checkbox"]').check
      find(".bulk-action-bar [data-bs-toggle='menu']").click
      find(".bulk-action-item", text: "Bulk Publish with Banner").click

      eventually do
        expect(page).to have_css("[data-behaviour='action-alerts-container'] .alert", wait: 0)
      end
      expect(page).to have_text("Bulk Publish Successful")
      expect(demo_form.reload.status).to eq("published")
    end
  end
end
