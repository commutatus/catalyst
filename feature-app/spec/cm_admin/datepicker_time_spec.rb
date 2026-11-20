require "rails_helper"

RSpec.describe "Datepicker", type: :system do
  include Warden::Test::Helpers

  let!(:admin_user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) do
    FactoryBot.create(:demo_form, name: "Test Form", birth_date: Date.new(2000, 1, 15),
      last_login_at: Time.utc(2024, 3, 10, 14, 30), is_active: true)
  end

  before { login_as(admin_user) }

  def with_config(**settings)
    originals = settings.keys.index_with { |key| CmAdmin.config.public_send(key) }
    settings.each { |key, value| CmAdmin.config.public_send(:"#{key}=", value) }
    yield
  ensure
    originals.each { |key, value| CmAdmin.config.public_send(:"#{key}=", value) }
  end

  def edit_field(field_name)
    visit "/cm_admin/demo_forms/#{demo_form.id}/edit"
    navigate_to_progressive_field(field_name)
    find("#demo_form_#{field_name}")
  end

  it "runs on the Bootstrap version the time extension patches" do
    visit "/cm_admin/demo_forms/#{demo_form.id}/edit"

    expect(page.evaluate_script("bootstrap.Datepicker.VERSION")).to eq("6.0.0-alpha.1"),
      "Bootstrap changed: recheck the private methods wrapped in cm_admin/utils/datepicker_time_extension.js"
  end

  it "reads a typed day-first date with display_date_format" do
    with_config(display_date_format: "%d/%m/%Y") do
      field = edit_field("birth_date")
      expect(field.value).to eq("15/01/2000")

      field.fill_in(with: "10/03/2024")
      field.send_keys(:tab)

      expect(page).to have_field("demo_form_birth_date", with: "10/03/2024")
      expect(find("input[name='demo_form[birth_date]']", visible: false).value).to eq("2024-03-10")
    end
  end

  it "uses a 24-hour clock for a display_datetime_format with %H" do
    with_config(display_datetime_format: "%d/%m/%Y %H:%M") do
      field = edit_field("last_login_at")
      shown = demo_form.last_login_at.in_time_zone(browser_timezone)
      expect(field.value).to eq(shown.strftime("%d/%m/%Y %H:%M"))

      field.click
      time_panel = find("[data-vc='calendar'] [data-vc='time']")
      expect(time_panel.find("[data-vc-time-input='hour'] input").value).to eq(shown.strftime("%H"))
      expect(time_panel).to have_no_css("[data-vc-time='keeping']")
    end
  end

  describe "in a form modal" do
    def open_reschedule_modal
      visit "/cm_admin/demo_forms"
      row = all("tbody tr").find { |tr| tr.text.include?("Test Form") }
      row.hover
      row.find(".btn-ghost[data-bs-toggle='menu']").click
      find(".popup-option", text: "Reschedule Login").click
      find("dialog[open] [data-datepicker-target='input']")
    end

    it "opens the calendar inside the dialog, below the field" do
      field = open_reschedule_modal
      field.click

      calendar = find("dialog[open] [data-vc='calendar']")
      field_box, calendar_box = [field, calendar].map do |element|
        page.evaluate_script("arguments[0].getBoundingClientRect().toJSON()", element)
      end
      expect(calendar_box["top"]).to be >= field_box["bottom"]
      expect(calendar_box["left"]).to be_within(2).of(field_box["left"])
    end

    it "saves the picked date and time" do
      field = open_reschedule_modal
      set_date(field[:id], "2024-05-01 09:15")
      click_button "Reschedule"

      eventually { expect(demo_form.reload.last_login_at).to eq(Time.find_zone(browser_timezone).local(2024, 5, 1, 9, 15)) }
    end
  end
end
