require "rails_helper"

RSpec.describe "Inline Editing", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:job) { FactoryBot.create(:job, title: "Platform Engineer", status: :draft) }

  before { login_as(user) }

  def cell(field)
    find("[data-inline-edit-field-value='#{field}']")
  end

  def expect_saved(field)
    expect(page).to have_css("[data-inline-edit-field-value='#{field}'].is-saved")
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
    expect_saved(:title)
    expect(job.reload.title).to eq("Staff Platform Engineer")
  end

  it "keeps the open icon on the same line as the editable value" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      value = cell(:title).find(".inline-edit__value").native.rect
      icon = find(".inline-edit__show-link").native.rect

      expect(icon.x).to be >= value.x + value.width
      expect(icon.y + (icon.height / 2.0)).to be_within(6).of(value.y + (value.height / 2.0))
    end
  end

  it "saves a string column with the check button" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      start_editing(:title).set("Backend Engineer")
      cell(:title).find("button[aria-label='Save']").click

      expect(cell(:title)).to have_css(".inline-edit__value", text: "Backend Engineer")
    end
    expect_saved(:title)
    expect(job.reload.title).to eq("Backend Engineer")
  end

  it "saves a string column on blur" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      start_editing(:title).set("Data Engineer")
      find("td[data-column-name='questions_count']").click

      expect(cell(:title)).to have_css(".inline-edit__value", text: "Data Engineer")
    end
    expect_saved(:title)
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

  it "closes a rejected draft on click-away without sending it again" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      input = start_editing(:title)
      input.send_keys([:control, "a"], :backspace)
      input.send_keys(:enter)
      expect(cell(:title)).to have_css(".inline-edit__hint--error", text: "Title can't be blank")

      find("td[data-column-name='questions_count']").click

      expect(cell(:title)).to have_css(".inline-edit__value", text: "Platform Engineer")
      expect(cell(:title)).to have_no_css(".inline-edit__error", visible: true)
    end
    expect(job.reload.title).to eq("Platform Engineer")
  end

  it "moves focus to the save button with Tab without saving" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      input = start_editing(:title)
      input.set("Tabbed Title")
      input.send_keys(:tab)

      expect(page.evaluate_script("document.activeElement.getAttribute('aria-label')")).to eq("Save")
      expect(cell(:title)).to have_css("input.form-control", visible: true)
      expect(job.reload.title).to eq("Platform Engineer")

      page.driver.browser.switch_to.active_element.send_keys(:enter)
      expect(cell(:title)).to have_css(".inline-edit__value", text: "Tabbed Title")
    end
    expect_saved(:title)
    expect(job.reload.title).to eq("Tabbed Title")
  end

  it "shows a rejected dropdown pick without offering retry" do
    demo_form = FactoryBot.create(:demo_form, name: "Rejected Record", status: :rejected, user:)
    visit "/catalyst/demo_forms?view_type=table"

    within("tr#row-#{demo_form.id}") do
      cell(:status).find(".inline-edit__trigger").click
      cell(:status).find(".menu [role='option']", text: "PUBLISHED").click

      expect(cell(:status)).to have_css(".inline-edit__error", text: "can publish only from draft status")
      expect(cell(:status)).to have_no_button("Retry")
      expect(cell(:status)).to have_css(".inline-edit__value", text: "REJECTED")
    end
    expect(demo_form.reload.status).to eq("rejected")
  end

  it "saves a dropdown pick immediately" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      cell(:status).find(".inline-edit__trigger").click
      cell(:status).find(".menu [role='option']", text: "OPEN").click

      expect(cell(:status)).to have_css(".inline-edit__value", text: "OPEN")
    end
    expect(page).to have_css(".toast", text: "Status changed to OPEN")
    expect_saved(:status)
    expect(job.reload.status).to eq("open")
  end

  it "undoes a dropdown pick from the toast" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      cell(:status).find(".inline-edit__trigger").click
      cell(:status).find(".menu [role='option']", text: "OPEN").click
    end
    find(".toast-action", text: "Undo").click

    within("tr#row-#{job.id}") { expect(cell(:status)).to have_css(".inline-edit__value", text: "DRAFT") }
    expect_saved(:status)
    expect(page).to have_no_css(".toast.show")
    expect(job.reload.status).to eq("draft")
  end

  it "undoes a pick after the table has reloaded" do
    visit "/catalyst/jobs"

    within("tr#row-#{job.id}") do
      cell(:status).find(".inline-edit__trigger").click
      cell(:status).find(".menu [role='option']", text: "OPEN").click
    end
    expect(page).to have_css(".toast-action")
    page.execute_script(<<~JS)
      const frame = document.querySelector("turbo-frame#index_records");
      frame.dataset.stale = "true";
      frame.addEventListener("turbo:frame-render", () => delete frame.dataset.stale, { once: true });
      frame.src = window.location.href;
    JS
    expect(page).to have_no_css("turbo-frame#index_records[data-stale]")
    find(".toast-action").click

    within("tr#row-#{job.id}") { expect(cell(:status)).to have_css(".inline-edit__value", text: "DRAFT") }
    expect_saved(:status)
    expect(job.reload.status).to eq("draft")
  end

  it "keeps line breaks when a text field is opened and left unchanged" do
    demo_form = FactoryBot.create(:demo_form, description: "First\r\nSecond", user:)
    visit "/catalyst/demo_forms/#{demo_form.id}"

    cell(:description).find(".inline-edit__trigger").click
    cell(:description).find("textarea").send_keys(:tab, :tab, :tab)

    expect(cell(:description)).to have_no_css("textarea", visible: true)
    expect(cell(:description)).to have_no_css(".inline-edit__saved")
    expect(demo_form.reload.description).to eq("First\r\nSecond")
  end

  it "adds a line to a text field with Shift+Enter and saves with Enter" do
    demo_form = FactoryBot.create(:demo_form, description: "First", user:)
    visit "/catalyst/demo_forms/#{demo_form.id}"

    cell(:description).find(".inline-edit__trigger").click
    cell(:description).find("textarea").send_keys(%i[shift enter], "Second", :enter)

    expect_saved(:description)
    expect(demo_form.reload.description).to eq("First\nSecond")
  end

  it "blocks saving a number field that does not hold a number" do
    demo_form = FactoryBot.create(:demo_form, price: 10, is_active: true, user:)
    visit "/catalyst/demo_forms/#{demo_form.id}"

    cell(:price).find(".inline-edit__trigger").click
    cell(:price).find("input").send_keys("12e", :enter)

    expect(cell(:price)).to have_css(".inline-edit__hint--error", text: "Enter a number")
    expect(demo_form.reload.price).to eq(10)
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

  it "flips a boolean from its menu on the show page" do
    demo_form = FactoryBot.create(:demo_form, name: "Toggle Record", age: 30, is_active: true, user:)
    visit "/catalyst/demo_forms/#{demo_form.id}"

    expect(cell(:is_active)).to have_css(".inline-edit__value", text: "Yes")
    cell(:is_active).find(".inline-edit__trigger").click
    cell(:is_active).find(".inline-edit__switch-item input[type='checkbox']", visible: true).click

    expect(cell(:is_active)).to have_css(".inline-edit__value", text: "No")
    expect(page).to have_css(".toast", text: "Is Active set to No")
    expect_saved(:is_active)
    expect(demo_form.reload.is_active).to eq(false)
  end

  it "edits fields on the show page" do
    visit "/catalyst/jobs/#{job.id}"

    input = start_editing(:title)
    input.set("Renamed Job")
    input.send_keys(:enter)

    expect(cell(:title)).to have_css(".inline-edit__value", text: "Renamed Job")
    expect_saved(:title)
    expect(job.reload.title).to eq("Renamed Job")

    cell(:status).find(".inline-edit__trigger").click
    cell(:status).find(".menu [role='option']", text: "CLOSED").click

    expect(cell(:status)).to have_css(".inline-edit__value", text: "CLOSED")
    expect_saved(:status)
    expect(job.reload.status).to eq("closed")
  end

  it "wraps long values on the show page but keeps table cells on one line" do
    long_name = "A very long demo form name that keeps going well past the width of a narrow show page column"
    demo_form = FactoryBot.create(:demo_form, name: long_name, user:)
    white_space = ->(selector) { page.evaluate_script("getComputedStyle(document.querySelector(#{selector.to_json})).whiteSpace") }

    visit "/catalyst/demo_forms/#{demo_form.id}"
    expect(white_space.call("[data-inline-edit-field-value='name'] .inline-edit__value")).to eq("normal")

    visit "/catalyst/demo_forms?view_type=table"
    expect(white_space.call("tr#row-#{demo_form.id} [data-inline-edit-field-value='name'] .inline-edit__value")).to eq("nowrap")
  end

  it "offers to add a value for an empty field" do
    demo_form = FactoryBot.create(:demo_form, name: "Empty Description", description: nil, user:)
    visit "/catalyst/demo_forms/#{demo_form.id}"

    trigger = cell(:description).find(".inline-edit__trigger")
    expect(trigger).to have_css(".inline-edit__empty", text: "—", visible: :all)
    trigger.hover

    expect(trigger).to have_css(".inline-edit__add", text: "+ Add description", visible: true)
  end
end
