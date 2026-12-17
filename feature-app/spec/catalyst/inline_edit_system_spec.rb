require "rails_helper"

RSpec.describe "Inline Editing", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:job) { FactoryBot.create(:job, title: "Platform Engineer", status: :draft) }

  before { login_as(user) }

  def cell(field)
    find("[data-inline-edit-field-value='#{field}']")
  end

  def start_editing(field)
    cell(field).find(".inline-edit__trigger").click
    cell(field).find("input.form-control", visible: true)
  end

  it "edits a string column on the index page with Enter" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      input = start_editing(:title)
      expect(cell(:title)).to have_css(".inline-edit__hint", text: "Enter save")
      input.set("Staff Platform Engineer")
      input.send_keys(:enter)

      expect(cell(:title)).to have_css(".inline-edit__value", text: "Staff Platform Engineer")
      expect(cell(:title)).to have_css(".inline-edit__saved")
    end
    expect(job.reload.title).to eq("Staff Platform Engineer")
  end

  it "saves a string column with the check button" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      start_editing(:title).set("Backend Engineer")
      cell(:title).find("button[aria-label='Save']").click

      expect(cell(:title)).to have_css(".inline-edit__value", text: "Backend Engineer")
    end
    expect(job.reload.title).to eq("Backend Engineer")
  end

  it "saves a string column on blur" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      start_editing(:title).set("Data Engineer")
      find("td[data-column-name='questions_count']").click

      expect(cell(:title)).to have_css(".inline-edit__value", text: "Data Engineer")
    end
    expect(job.reload.title).to eq("Data Engineer")
  end

  it "cancels a string edit with Escape" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      input = start_editing(:title)
      input.set("Discarded Name")
      input.send_keys(:escape)

      expect(cell(:title)).to have_css(".inline-edit__value", text: "Platform Engineer")
    end
    expect(job.reload.title).to eq("Platform Engineer")
  end

  it "cancels a string edit with the cancel button" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      start_editing(:title).set("Discarded Name")
      cell(:title).find("button[aria-label='Cancel']").click

      expect(cell(:title)).to have_css(".inline-edit__value", text: "Platform Engineer")
    end
    expect(job.reload.title).to eq("Platform Engineer")
  end

  it "keeps the editor open with the validation message when the save is rejected" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      input = start_editing(:title)
      input.send_keys([:control, "a"], :backspace)
      input.send_keys(:enter)

      expect(cell(:title)).to have_css(".inline-edit__hint--error", text: "Title can't be blank")
      expect(cell(:title)).to have_css("input.form-control.is-invalid", visible: true)
    end
    expect(job.reload.title).to eq("Platform Engineer")
  end

  it "saves a dropdown pick immediately and offers undo" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      cell(:status).find(".inline-edit__trigger").click
      cell(:status).find(".menu [role='option']", text: "OPEN").click

      expect(cell(:status)).to have_css(".inline-edit__value", text: "OPEN")
    end
    expect(page).to have_css(".inline-edit__toast", text: "Status changed to OPEN")
    expect(job.reload.status).to eq("open")

    find(".inline-edit__undo").click

    within("tr#row-#{job.id}") do
      expect(cell(:status)).to have_css(".inline-edit__value", text: "DRAFT")
    end
    expect(job.reload.status).to eq("draft")
  end

  it "reverts the value and offers retry when the save fails" do
    visit "/catalyst/jobs"
    page.execute_script(<<~JS)
      const realFetch = window.fetch;
      window.fetch = (url, options) =>
        options?.method === "PATCH" ? Promise.reject(new TypeError("offline")) : realFetch(url, options);
    JS

    within("tr#row-#{job.id}") do
      cell(:status).find(".inline-edit__trigger").click
      cell(:status).find(".menu [role='option']", text: "CLOSED").click

      expect(cell(:status)).to have_css(".inline-edit__error", text: "Couldn't save — change reverted.")
      expect(cell(:status)).to have_css(".inline-edit__value", text: "DRAFT")
      expect(cell(:status)).to have_button("Retry")
    end
    expect(job.reload.status).to eq("draft")
  end

  it "flips a boolean from its menu on the show page and offers undo" do
    demo_form = FactoryBot.create(:demo_form, name: "Toggle Record", age: 30, is_active: true, user:)
    visit "/catalyst/demo_forms/#{demo_form.id}"

    expect(cell(:is_active)).to have_css(".inline-edit__value", text: "Yes")
    cell(:is_active).find(".inline-edit__trigger").click
    cell(:is_active).find(".inline-edit__switch-item input[type='checkbox']", visible: true).click

    expect(cell(:is_active)).to have_css(".inline-edit__value", text: "No")
    expect(page).to have_css(".inline-edit__toast", text: "Is Active set to No")
    expect(demo_form.reload.is_active).to eq(false)

    find(".inline-edit__undo").click

    expect(cell(:is_active)).to have_css(".inline-edit__value", text: "Yes")
    expect(demo_form.reload.is_active).to eq(true)
  end

  it "edits fields on the show page" do
    visit "/catalyst/jobs/#{job.id}"

    input = start_editing(:title)
    input.set("Renamed Job")
    input.send_keys(:enter)

    expect(cell(:title)).to have_css(".inline-edit__value", text: "Renamed Job")
    expect(job.reload.title).to eq("Renamed Job")

    cell(:status).find(".inline-edit__trigger").click
    cell(:status).find(".menu [role='option']", text: "CLOSED").click

    expect(cell(:status)).to have_css(".inline-edit__value", text: "CLOSED")
    expect(job.reload.status).to eq("closed")
  end

  it "offers to add a value for an empty field" do
    demo_form = FactoryBot.create(:demo_form, name: "Empty Description", description: nil, user:)
    visit "/catalyst/demo_forms/#{demo_form.id}"

    trigger = cell(:description).find(".inline-edit__trigger")
    expect(trigger).to have_css(".inline-edit__empty", text: "—")
    trigger.hover

    expect(trigger).to have_css(".inline-edit__add", text: "+ Add description", visible: true)
  end
end
