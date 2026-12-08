require "rails_helper"

RSpec.describe Catalyst::UI::Datepicker::Component do
  it "renders the wrapper with the datepicker controller and mode" do
    render_inline(described_class.new(mode: :date, name: "demo[birth_date]"))

    expect(page).to have_css(".datepicker-wrapper[data-controller='datepicker'][data-datepicker-mode-value='date']")
  end

  it "renders an unnamed visible input tagged as the input target" do
    render_inline(described_class.new(mode: :date, name: "demo[birth_date]"))

    expect(page).to have_css("input[type='text'][autocomplete='off'][data-datepicker-target='input']:not([name])")
  end

  it "merges extra visible_input_attrs attributes and data into the visible input" do
    render_inline(described_class.new(mode: :datetime, name: "demo[starts_at]",
      visible_input_attrs: {class: "field-control required", placeholder: "Select start", data: {timezone: "Asia/Kolkata"}}))

    expect(page).to have_css("input.field-control.required[placeholder='Select start'][data-timezone='Asia/Kolkata'][data-datepicker-target='input']")
  end

  it "renders a hidden input carrying the name and ISO value" do
    render_inline(described_class.new(mode: :date, name: "demo[birth_date]", value: "2026-11-23"))

    expect(page).to have_css("input[type='hidden'][name='demo[birth_date]'][value='2026-11-23'][data-datepicker-target='value']", visible: :hidden)
  end

  it "renders a nameless hidden input when no name is given" do
    render_inline(described_class.new(mode: :date_range, value: "2026-11-20 to 2026-11-23"))

    expect(page).to have_css("input[type='hidden']:not([name])[value='2026-11-20 to 2026-11-23'][data-datepicker-target='value']", visible: :hidden)
  end

  it "merges extra hidden_input_attrs attributes and data into the hidden input" do
    render_inline(described_class.new(mode: :date_range, name: "advanced_filter_value",
      hidden_input_attrs: {data: {behaviour: "value-input", filter_type: "date"}}))

    expect(page).to have_css("input[data-behaviour='value-input'][data-filter-type='date'][data-datepicker-target='value']", visible: :hidden)
  end

  it "disables the hidden input and clear button when the visible input is disabled" do
    render_inline(described_class.new(mode: :date, name: "demo[birth_date]", visible_input_attrs: {disabled: true}))

    expect(page).to have_css("input[data-datepicker-target='value'][disabled]", visible: :hidden)
    expect(page).to have_css("button.datepicker-clear-btn[disabled]")
  end

  it "hides the clear button without a value and shows it with one" do
    render_inline(described_class.new(mode: :date, name: "demo[birth_date]"))
    expect(page).to have_css("button.datepicker-clear-btn.hidden[data-action='datepicker#clear']")

    render_inline(described_class.new(mode: :date, name: "demo[birth_date]", value: "2026-11-23"))
    expect(page).to have_css("button.datepicker-clear-btn:not(.hidden)")
  end

  it "omits the clear button when not clearable" do
    render_inline(described_class.new(mode: :date_range, value: "2026-11-20 to 2026-11-23", clearable: false))

    expect(page).not_to have_css("button.datepicker-clear-btn")
  end

  it "rejects unknown modes" do
    expect { described_class.new(mode: :time, name: "demo[birth_date]") }
      .to raise_error(ArgumentError, /mode must be one of/)
  end
end
