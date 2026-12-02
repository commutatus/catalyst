require "rails_helper"

RSpec.describe Catalyst::UI::Table::Component do
  let(:columns) do
    [
      Catalyst::TableColumn.new(name: "title", label: "Title"),
      Catalyst::TableColumn.new(name: "status", label: "Status", field_type: :badge)
    ]
  end

  def render_table(**options, &block)
    block ||= ->(_table) { "<tr><td>First post</td><td>draft</td></tr>".html_safe }
    render_inline(described_class.new(columns:, **options), &block)
  end

  it "renders a header per column and the block as the body" do
    render_table

    expect(page).to have_css("thead th[scope='col'][data-field-type='string']", text: "Title")
    expect(page).to have_css("thead th[data-field-type='badge']", text: "Status")
    expect(page).to have_css("tbody tr td", text: "First post")
  end

  it "picks the wrapper and table classes from the variant" do
    render_table
    expect(page).to have_css(".table-wrapper[data-controller='index-table'] > table.index-table")

    render_table(variant: :nested)
    expect(page).to have_css(".nested-table-wrapper > table.nested-table")

    render_table(variant: :form)
    expect(page).to have_css(".nested-form-table-wrapper > table.nested-form-table")
  end

  it "rejects an unknown variant" do
    expect { described_class.new(columns:, variant: :fancy) }.to raise_error(ArgumentError, /variant must be one of/)
  end

  it "appends extra wrapper, table and body attributes" do
    render_table(variant: :form, wrapper_html: {"data-table-name" => "items"},
      table_html: {class: "grid-table"}, body_html: {:class => "rows", "data-section" => "body"})

    expect(page).to have_css(".nested-form-table-wrapper[data-table-name='items'] table.nested-form-table.grid-table")
    expect(page).to have_css("tbody.rows[data-section='body']")
  end

  it "renders leading and trailing header slots around the columns" do
    render_table do |table|
      table.with_leading_header { "<th class='lead'>#</th>".html_safe }
      table.with_trailing_header { "<th class='trail'></th>".html_safe }
      ""
    end

    expect(page.all("thead th").map { |th| th[:class].to_s }).to eq(["lead", "", "", "trail"])
  end

  it "renders custom header content through the header lambda" do
    render_table(header: ->(column) { "#{column.header_text}!" })

    expect(page).to have_css("thead th", text: "Title!")
  end

  it "renders the empty message across every header when empty" do
    render_table(empty: true, empty_message: "No records found") do |table|
      table.with_leading_header { "<th></th>".html_safe }
      "<tr class='row'></tr>".html_safe
    end

    expect(page).to have_css("tbody td.text-center[colspan='3']", text: "No records found")
    expect(page).to have_no_css("tbody tr.row")
  end

  it "shows the placeholder header when there are no columns" do
    render_inline(described_class.new(columns: [], placeholder: "No columns defined"))

    expect(page).to have_css("thead th", text: "No columns defined")
  end
end
