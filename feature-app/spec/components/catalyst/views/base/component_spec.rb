require "rails_helper"

RSpec.describe Catalyst::Views::Base::Component do
  let(:row_class) { Struct.new(:id, :title, :status) }
  let(:records) { [row_class.new(1, "First post", "draft"), row_class.new(2, "Second post", "live")] }
  let(:columns) do
    [
      Catalyst::Models::Column.new("title", field_type: :string),
      Catalyst::Models::Column.new("status", field_type: :badge)
    ]
  end

  def render_view(columns: self.columns, rows: records, per_page: 20, **context)
    view = Catalyst::Models::Views::Base.new(name: "posts", source: -> { rows }, per_page:)
    view.columns = columns
    context = Catalyst::Models::Views::Context.new(**context)
    render_inline(described_class.new(view:, result: view.load(params: {}, context:), context:))
  end

  it "renders a header cell and a body cell per visible column" do
    render_view

    expect(page).to have_css("table.index-table thead th[data-column-name='title']", text: "Title")
    expect(page).to have_css("table.index-table thead th[data-column-name='status']", text: "Status")
    expect(page).to have_css("tbody tr.body-row#row-1 td[data-column-name='title']", text: "First post")
    expect(page).to have_css("tbody tr.body-row#row-2 td[data-column-name='status']", text: "live")
  end

  it "marks the cells with the column field type and label" do
    render_view

    expect(page).to have_css("th[data-field-type='string']")
    expect(page).to have_css("td[data-label='Status'] .cell-content-wrapper[data-field-type='badge']")
  end

  it "skips columns hidden by display_if" do
    hidden = Catalyst::Models::Column.new("status", field_type: :badge, display_if: ->(_user) { false })
    render_view(columns: [columns.first, hidden])

    expect(page).to have_css("th", count: 1)
    expect(page).to have_no_css("[data-column-name='status']")
  end

  it "keeps the view's non-viewable columns in the DOM hidden with d-none" do
    not_viewable = Catalyst::Models::Column.new("status", field_type: :badge, viewable: false)
    render_view(columns: [columns.first, not_viewable])

    expect(page).to have_css("thead th.d-none[data-column-name='status']")
    expect(page).to have_css("tbody td.d-none[data-column-name='status']")
    expect(page).to have_css("th", count: 2)
  end

  it "uses the page view's selected and hidden columns when the context has them" do
    render_view(selected_columns: [columns.last], hidden_columns: [columns.first])

    expect(page).to have_css("thead th:first-child[data-column-name='status']")
    expect(page).to have_css("thead th.d-none[data-column-name='title']")
  end

  it "evaluates display_if for the context's viewer" do
    admin_only = Catalyst::Models::Column.new("status", field_type: :badge, display_if: ->(user) { user&.admin })

    render_view(columns: [columns.first, admin_only])
    expect(page).to have_no_css("[data-column-name='status']")

    render_view(columns: [columns.first, admin_only], viewer: Struct.new(:admin).new(true))
    expect(page).to have_css("th[data-column-name='status']")
  end

  it "supports dashboard-style hash columns" do
    render_view(columns: [{field: :title, label: "Headline", field_type: :string}])

    expect(page).to have_css("th", text: "Headline")
    expect(page).to have_css("td", text: "First post")
  end

  it "renders select-all and per-row checkboxes when selectable" do
    render_view(selectable: true, bulk_actions: [:publish])

    expect(page).to have_css("table[data-bulk-actions='present']")
    expect(page).to have_css("th.check-box-space [data-behaviour='bulk-action-select-all']")
    expect(page).to have_css("td.check-box-space [data-behaviour='bulk-action-checkbox'][data-ar-object-id='2']")
  end

  it "marks the table selectable for export-only checkboxes, without bulk actions" do
    render_view(selectable: true)

    expect(page).to have_css("table[data-selectable='true'][data-bulk-actions='false']")
    expect(page).to have_css("td.check-box-space [data-behaviour='bulk-action-checkbox']")
  end

  it "marks the table not selectable when there is no checkbox column" do
    render_view

    expect(page).to have_css("table[data-selectable='false']")
    expect(page).to have_no_css("td.check-box-space")
  end

  it "wraps the first column cell in the record_link when given one" do
    render_view(record_link: ->(record, _column) { "/posts/#{record.id}" })

    expect(page).to have_css("tr#row-1 td[data-column-name='title'] a[href='/posts/1'][data-turbo-frame='_top']", text: "First post")
    expect(page).to have_no_css("td[data-column-name='status'] a")
  end

  it "falls back to the href for link text when link_text returns nothing" do
    render_view(record_link: ->(record, _column) { "/posts/#{record.id}" }, link_text: ->(_record, _column) {})

    expect(page).to have_css("tr#row-1 td a[href='/posts/1']", text: "/posts/1")
  end

  it "renders the row actions column when the context has an actions model" do
    # Referencing the class forces autoload so the model registers with Catalyst.
    render_view(actions_model: Catalyst::Model.find_by(name: BlogPost.name))

    expect(page).to have_css("th[data-field-type='action-cell-th']")
    expect(page).to have_css("td.row-action-cell .row-action-tool")
  end

  it "renders the empty message across all columns" do
    render_view(rows: [], selectable: true, empty_message: "No records found")

    expect(page).to have_css("tbody td.text-center[colspan='3']", text: "No records found")
  end

  it "shows a placeholder header when the view has no columns" do
    render_view(columns: [], rows: [])

    expect(page).to have_css("thead th", text: "No columns defined")
  end

  it "shows the records count when the context names the records" do
    render_view(records_name: "posts")

    expect(page).to have_css(".table-info-section .table-total-count", text: "2 posts found")
  end

  it "renders the pagination bar under the table" do
    render_view(rows: records * 23, per_page: 20)

    expect(page).to have_css(".table-wrapper + .pagination-bar")
    expect(page).to have_css(".pagination-bar .count-text", text: "Showing 1 to 20 out of 46")
  end

  it "renders a pagination bar only past one page when asked to" do
    render_view(paginate: :when_multiple_pages)
    expect(page).to have_no_css(".pagination-bar")

    render_view(rows: records * 23, paginate: :when_multiple_pages)
    expect(page).to have_css(".pagination-bar")
  end

  it "renders no pagination bar when paginate is :never" do
    render_view(paginate: :never)

    expect(page).to have_no_css(".pagination-bar")
  end
end
