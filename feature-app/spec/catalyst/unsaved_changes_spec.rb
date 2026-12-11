require "rails_helper"

RSpec.describe "Unsaved changes detection", type: :system do
  include Warden::Test::Helpers

  let(:user) { Catalyst::Testing.create_user(ct_role: Catalyst::Testing.full_access_role) }
  let(:message) { "You have unsaved changes. Are you sure you want to leave this page?" }

  before do
    login_as(user, scope: Catalyst::Testing.warden_scope(user))
  end

  it "does not prompt when the form is unchanged" do
    visit "/catalyst/leave_types/new"

    page.evaluate_script("Turbo.visit('/catalyst/leave_types')")

    expect(page).to have_current_path("/catalyst/leave_types")
  end

  it "prompts before Turbo navigation and cancels when dismissed" do
    visit "/catalyst/leave_types/new"
    fill_in "leave_type_name", with: "Casual"

    dismiss_confirm(message) do
      page.evaluate_script("Turbo.visit('/catalyst/leave_types')")
    end

    expect(page).to have_current_path("/catalyst/leave_types/new")

    accept_confirm(message) do
      page.evaluate_script("Turbo.visit('/catalyst/leave_types')")
    end

    expect(page).to have_current_path("/catalyst/leave_types")
  end

  it "does not prompt after the change is reverted" do
    visit "/catalyst/leave_types/new"
    fill_in "leave_type_name", with: "Casual"
    fill_in "leave_type_name", with: ""

    page.evaluate_script("Turbo.visit('/catalyst/leave_types')")

    expect(page).to have_current_path("/catalyst/leave_types")
  end

  it "does not prompt after a successful submit" do
    visit "/catalyst/leave_types/new"
    fill_in "leave_type_name", with: "Casual"
    fill_in "leave_type_annual_quota", with: "12"

    click_button "Submit"

    expect(page).to have_current_path(%r{/catalyst/leave_types/\d+})
    expect(LeaveType.find_by(name: "Casual")).to be_present
  end

  it "still prompts after a failed validation" do
    visit "/catalyst/leave_types/new"
    fill_in "leave_type_name", with: "Invalid quota"
    fill_in "leave_type_annual_quota", with: "0"

    click_button "Submit"

    expect(page).to have_current_path(%r{/catalyst/leave_types/?})
    expect(page).to have_text("Annual quota must be greater than 0")
    expect(page.find("form.ct_leavetype_form")["data-controller"].split).to include("unsaved-changes")
    dismiss_confirm(message) do
      page.evaluate_script("Turbo.visit('/catalyst/leave_types')")
    end

    expect(page).to have_current_path(%r{/catalyst/leave_types/?})
  end

  it "does not prompt after reverting changes following a failed validation" do
    visit "/catalyst/leave_types/new"
    fill_in "leave_type_name", with: "Invalid quota"
    fill_in "leave_type_annual_quota", with: "0"

    click_button "Submit"

    expect(page).to have_text("Annual quota must be greater than 0")

    fill_in "leave_type_name", with: ""
    fill_in "leave_type_annual_quota", with: ""
    page.evaluate_script("Turbo.visit('/catalyst/leave_types')")

    expect(page).to have_current_path("/catalyst/leave_types")
  end

  it "detects programmatic rich text changes" do
    visit "/catalyst/leave_types/new"
    page.execute_script(<<~JS)
      document.querySelector("lexxy-editor").value = "<p>Programmatic rich text change</p>"
    JS

    expect(page).to have_text("Programmatic rich text change")
    dismiss_confirm(message) do
      page.evaluate_script("Turbo.visit('/catalyst/leave_types')")
    end

    expect(page).to have_current_path("/catalyst/leave_types/new")
  end

  it "detects phone country changes when the digits stay the same" do
    demo_form = FactoryBot.create(:demo_form, phone: "+18005551234")
    visit "/catalyst/demo_forms/#{demo_form.id}/edit"
    navigate_to_progressive_field("phone")
    expect(page).to have_css(".iti__selected-country")
    form_page_url = page.current_url

    find(".iti__selected-country").click
    find(".iti__country[data-country-code='gb']").click

    dismiss_confirm(message) do
      page.evaluate_script("Turbo.visit('/catalyst/demo_forms')")
    end

    expect(page.current_url).to eq(form_page_url)
  end

  it "marks drawer forms saved after a successful save" do
    visit "/catalyst/blog_posts/new"
    find(".drawer-btn", text: "New Blog Category").click
    expect(page).to have_selector("dialog.drawer form")

    within "dialog.drawer" do
      fill_in "blog_category_name", with: "Drawer Category"
      click_button "Submit"
    end

    expect(page).to have_no_selector("dialog.drawer[open]")
    eventually do
      expect(BlogCategory.exists?(name: "Drawer Category")).to be(true)
      expect(page.evaluate_script(<<~JS)).to be(false)
        (() => {
          const form = document.querySelector("dialog.drawer form");
          const controller = window.Stimulus.getControllerForElementAndIdentifier(form, "unsaved-changes");
          return controller?.check() ?? null;
        })()
      JS
    end
  end

  context "with a file upload form" do
    it "does not prompt when the file input is empty" do
      visit "/catalyst/jobs/new"

      page.evaluate_script("Turbo.visit('/catalyst/jobs')")

      expect(page).to have_current_path("/catalyst/jobs")
    end

    it "detects file input changes" do
      visit "/catalyst/jobs/new"
      attach_file "job_additional_file", Rails.root.join("spec/support/fixtures/sample.pdf"), make_visible: true

      expect(page).to have_css(".ct-upload-progress.complete", text: "Complete")
      dismiss_confirm(message) do
        page.evaluate_script("Turbo.visit('/catalyst/jobs')")
      end

      expect(page).to have_current_path("/catalyst/jobs/new")
    end
  end

  context "with a progressive form" do
    it "does not prompt when the form is unchanged" do
      visit "/catalyst/demo_forms/new"

      page.evaluate_script("Turbo.visit('/catalyst/demo_forms')")

      expect(page).to have_current_path("/catalyst/demo_forms")
    end

    it "discards without prompting when the draft is empty" do
      visit "/catalyst/demo_forms"
      visit "/catalyst/demo_forms/new"

      click_button "Discard"

      expect(page).to have_current_path("/catalyst/demo_forms")
    end
  end
end
