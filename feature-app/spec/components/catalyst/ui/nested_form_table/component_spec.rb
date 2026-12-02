require "rails_helper"

RSpec.describe Catalyst::UI::NestedFormTable::Component do
  let(:fields) do
    [
      Catalyst::Models::FormField.new(:title, :string),
      Catalyst::Models::FormField.new(:quantity, :integer, label: "Qty")
    ]
  end
  let(:rows) { "<tr class='nested-fields'><td>input</td></tr>".html_safe }

  def render_table(**options)
    render_inline(described_class.new(fields:, **options)) { rows }
  end

  it "renders the form table with the rows inside the insertion tbody" do
    render_table(body_class: "insert-ct-nested-position-7")

    expect(page).to have_css(".nested-form-table-wrapper > table.nested-form-table")
    expect(page).to have_css("thead th[data-field-type='string'][data-action-title-pad='0']", text: "Title")
    expect(page).to have_css("thead th[data-field-type='integer']", text: "Qty")
    expect(page).to have_css("tbody.insert-ct-nested-position-7[data-section='nested-form-body'] tr.nested-fields")
  end

  it "titles the first column with the table title" do
    render_table(title: "Line items")

    expect(page).to have_css("thead th:first-child", text: "Line items")
  end

  it "adds a header spanning the action cells and a serial number header" do
    render_table(action_columns: 2, serial_numbers: true)

    expect(page).to have_css("thead th[data-behaviour='action-icons'][colspan='2'][data-action-title-pad='2']")
    expect(page).to have_css("thead th[data-ct-header='ct_serial_no']", text: "Sl No.")
    expect(page).to have_css("thead th", count: 4)
  end

  it "marks required columns and adds the drawer button" do
    render_table(required: [:quantity], drawer_urls: {title: "/catalyst/authors/fetch_drawer"})

    expect(page).to have_css("th[data-field-type='integer'] span.required-label", text: "Qty")
    expect(page).to have_no_css("th[data-field-type='string'] span.required-label")
    expect(page).to have_css("th .nested-drawer-btn-container .drawer-btn[data-behaviour='offcanvas'][data-drawer-fetch-url='/catalyst/authors/fetch_drawer']", text: "Add")
  end

  context "with the grid layout" do
    it "stretches the first header over the action cells" do
      render_table(layout: :grid, action_columns: 2, grid_columns: 4, body_class: "insert-ct-nested-position-7")

      expect(page).to have_css("thead th", count: 2)
      expect(page).to have_css("thead th:first-child[colspan='3'][data-action-title-pad='3']", text: "Title")
      expect(page).to have_css("tbody.grid-template-column-4.insert-ct-nested-position-7")
      expect(page).to have_no_css("table.grid-table")
    end

    it "starts in the grid view when grid_active" do
      render_table(layout: :grid, grid_active: true)

      expect(page).to have_css("table.nested-form-table.grid-table")
    end
  end

  it "rejects an unknown layout" do
    expect { described_class.new(fields:, layout: :cards) }.to raise_error(ArgumentError, /layout must be one of/)
  end
end
