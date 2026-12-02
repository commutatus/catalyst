require "rails_helper"

RSpec.describe Catalyst::UI::NestedTable::Component do
  let(:row_class) { Struct.new(:id, :title, :quantity) }
  let(:records) { [row_class.new(1, "Widget", 2), row_class.new(2, "Gadget", 5)] }
  let(:fields) do
    [
      Catalyst::Models::Field.new(:title, label: "Item"),
      Catalyst::Models::Field.new(:quantity, field_type: :integer, header_html_attrs: {"data-width" => "narrow"})
    ]
  end

  it "renders the nested show table with a column per field" do
    render_inline(described_class.new(fields:, records:, name: :line_items))

    expect(page).to have_css(".nested-table-wrapper.card-info__description[data-table-name='line_items'] table.nested-table")
    expect(page).to have_css("thead th[data-field-type='string']", text: "Item")
    expect(page).to have_css("thead th[data-field-type='integer'][data-width='narrow']", text: "Quantity")
    expect(page).to have_css("tbody tr", count: 2)
    expect(page).to have_css("tbody td[data-field-type='integer'][data-width='narrow'] .cell-content-wrapper", text: "5")
  end

  it "does not truncate cells" do
    render_inline(described_class.new(fields:, records:))

    expect(page).to have_no_css(".cell-content-wrapper.text-ellipsis")
  end

  it "renders the label as a heading" do
    render_inline(described_class.new(fields:, records:, label: "line items"))

    expect(page).to have_css(".card-info > .card-info__label", text: "Line Items")
  end

  it "numbers the rows when serial numbers are on" do
    render_inline(described_class.new(fields:, records:, serial_numbers: true))

    expect(page).to have_css("thead th[data-ct-header='ct_serial_no']", text: "Sl No.")
    expect(page.all("tbody td[data-ct-header='ct_serial_no']").map(&:text)).to eq(%w[1 2])
  end

  it "renders a single record as one row and nil as none" do
    render_inline(described_class.new(fields:, records: records.first))
    expect(page).to have_css("tbody tr", count: 1)

    render_inline(described_class.new(fields:, records: nil))
    expect(page).to have_css("thead th", count: 2)
    expect(page).to have_no_css("tbody tr")
  end
end
