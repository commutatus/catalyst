require "rails_helper"

RSpec.describe "Inline Editing", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:job) { FactoryBot.create(:job, title: "Platform Engineer", status: :draft) }

  before { login_as(user) }

  def confirm_inline_edit
    find(".inline-edit__confirm-modal [data-inline-edit-confirm]").click
  end

  def cancel_inline_edit
    find(".inline-edit__confirm-modal .btn-secondary").click
  end

  it "edits a string column on the index page with Enter" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      find("[data-inline-edit-field-value='title'] .inline-edit__display").click
      input = find("[data-inline-edit-field-value='title'] .inline-edit__input", visible: true)
      input.set("Staff Platform Engineer")
      input.send_keys(:enter)
    end
    confirm_inline_edit

    expect(page).to have_css(".inline-edit__display", text: "Staff Platform Engineer")
    expect(job.reload.title).to eq("Staff Platform Engineer")
  end

  it "saves a string column on blur" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      find("[data-inline-edit-field-value='title'] .inline-edit__display").click
      input = find("[data-inline-edit-field-value='title'] .inline-edit__input", visible: true)
      input.set("Backend Engineer")
      find("td[data-column-name='questions_count']").click
    end
    confirm_inline_edit

    expect(page).to have_css(".inline-edit__display", text: "Backend Engineer")
    expect(job.reload.title).to eq("Backend Engineer")
  end

  it "does not save when the confirmation is cancelled" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      find("[data-inline-edit-field-value='title'] .inline-edit__display").click
      input = find("[data-inline-edit-field-value='title'] .inline-edit__input", visible: true)
      input.set("Discarded Name")
      input.send_keys(:enter)
    end
    cancel_inline_edit

    expect(page).to have_css(".inline-edit__display", text: "Platform Engineer")
    expect(job.reload.title).to eq("Platform Engineer")
  end

  it "cancels a string edit with Escape" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      find("[data-inline-edit-field-value='title'] .inline-edit__display").click
      input = find("[data-inline-edit-field-value='title'] .inline-edit__input", visible: true)
      input.set("Discarded Name")
      input.send_keys(:escape)
      expect(page).to have_css(".inline-edit__display", text: "Platform Engineer")
    end
    expect(job.reload.title).to eq("Platform Engineer")
  end

  it "changes an enum column via the dropdown" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      find("[data-inline-edit-field-value='status'] .inline-edit__display").click
      find("[data-inline-edit-field-value='status'] .inline-edit__select", visible: true).select("Open")
    end
    confirm_inline_edit

    expect(page).to have_css("[data-inline-edit-field-value='status'] .inline-edit__display", text: "OPEN")
    expect(job.reload.status).to eq("open")
  end

  it "shows an inline error when the update fails validation" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      find("[data-inline-edit-field-value='title'] .inline-edit__display").click
      input = find("[data-inline-edit-field-value='title'] .inline-edit__input", visible: true)
      input.send_keys([:control, "a"], :backspace)
      input.send_keys(:enter)
    end
    confirm_inline_edit

    expect(page).to have_css(".inline-edit__error", text: "Title can't be blank")
    expect(job.reload.title).to eq("Platform Engineer")
  end

  it "keeps the edit icon visible after a save" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      find("[data-inline-edit-field-value='title'] .inline-edit__display").click
      input = find("[data-inline-edit-field-value='title'] .inline-edit__input", visible: true)
      input.set("Staff Platform Engineer")
      input.send_keys(:enter)
    end
    confirm_inline_edit

    expect(page).to have_css(
      "[data-inline-edit-field-value='title'] .inline-edit__display .inline-edit__icon",
      visible: :all
    )
  end

  it "toggles a boolean field on the show page" do
    demo_form = FactoryBot.create(:demo_form, name: "Toggle Record", age: 30, is_active: true, user:)
    visit "/catalyst/demo_forms/#{demo_form.id}"

    toggle = find("[data-inline-edit-field-value='is_active'] .inline-edit__switch input[type='checkbox']")
    expect(toggle).to be_checked
    toggle.click
    confirm_inline_edit

    expect(page).to have_css("[data-inline-edit-field-value='is_active'] .inline-edit__display", text: "No")
    expect(demo_form.reload.is_active).to eq(false)
  end

  it "reverts the toggle when the confirmation is cancelled" do
    demo_form = FactoryBot.create(:demo_form, name: "Toggle Record", age: 30, is_active: true, user:)
    visit "/catalyst/demo_forms/#{demo_form.id}"

    find("[data-inline-edit-field-value='is_active'] .inline-edit__switch input[type='checkbox']").click
    cancel_inline_edit

    expect(page).to have_css("[data-inline-edit-field-value='is_active'] .inline-edit__display", text: "Yes")
    expect(demo_form.reload.is_active).to eq(true)
  end

  it "edits fields on the show page" do
    visit "/catalyst/jobs/#{job.id}"

    find("[data-inline-edit-field-value='title'] .inline-edit__display").click
    input = find("[data-inline-edit-field-value='title'] .inline-edit__input", visible: true)
    input.set("Renamed Job")
    input.send_keys(:enter)
    confirm_inline_edit

    expect(page).to have_css(".inline-edit__display", text: "Renamed Job")
    expect(job.reload.title).to eq("Renamed Job")

    find("[data-inline-edit-field-value='status'] .inline-edit__display").click
    find("[data-inline-edit-field-value='status'] .inline-edit__select", visible: true).select("Closed")
    confirm_inline_edit

    expect(page).to have_css("[data-inline-edit-field-value='status'] .inline-edit__display", text: "CLOSED")
    expect(job.reload.status).to eq("closed")
  end
end
