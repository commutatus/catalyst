require "rails_helper"

RSpec.describe CmAdmin::UI::Datepicker::Component do
  it "renders the wrapper with the datepicker controller and mode" do
    render_inline(described_class.new(mode: :date, name: "demo[birth_date]"))

    expect(page).to have_css(".datepicker-wrapper[data-controller='datepicker'][data-datepicker-mode-value='date']")
  end

  it "renders an unnamed visible input tagged as the input target" do
    render_inline(described_class.new(mode: :date, name: "demo[birth_date]"))

    expect(page).to have_css("input[type='text'][autocomplete='off'][data-datepicker-target='input']:not([name])")
  end

  it "merges extra input attributes and data into the visible input" do
    render_inline(described_class.new(mode: :datetime, name: "demo[starts_at]",
      input: {class: "field-control required", placeholder: "Select start", data: {timezone: "Asia/Kolkata"}}))

    expect(page).to have_css("input.field-control.required[placeholder='Select start'][data-timezone='Asia/Kolkata'][data-datepicker-target='input']")
  end

  it "renders a hidden input carrying the name and ISO value" do
    render_inline(described_class.new(mode: :date, name: "demo[birth_date]", value: "2026-11-23"))

    expect(page).to have_css("input[type='hidden'][name='demo[birth_date]'][value='2026-11-23'][data-datepicker-target='value']", visible: :hidden)
  end

  it "disables the hidden input when the visible input is disabled" do
    render_inline(described_class.new(mode: :date, name: "demo[birth_date]", input: {disabled: true}))

    expect(page).to have_css("input[data-datepicker-target='value'][disabled]", visible: :hidden)
  end

  it "hides the clear button without a value and shows it with one" do
    render_inline(described_class.new(mode: :date, name: "demo[birth_date]"))
    expect(page).to have_css("button.datepicker-clear-btn.hidden[data-action='datepicker#clear']")

    render_inline(described_class.new(mode: :date, name: "demo[birth_date]", value: "2026-11-23"))
    expect(page).to have_css("button.datepicker-clear-btn:not(.hidden)")
  end

  it "rejects unknown modes" do
    expect { described_class.new(mode: :range, name: "demo[birth_date]") }
      .to raise_error(ArgumentError, /mode must be one of/)
  end
end
