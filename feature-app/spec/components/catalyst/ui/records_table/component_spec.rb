require "rails_helper"

RSpec.describe Catalyst::UI::RecordsTable::Component do
  let(:row_class) { Struct.new(:id, :title, :status) }
  let(:records) { [row_class.new(1, "First post", "draft"), row_class.new(2, "Second post", "live")] }
  let(:columns) do
    [
      Catalyst::Models::Column.new("title", field_type: :string),
      Catalyst::Models::Column.new("status", field_type: :badge)
    ]
  end

  it "renders a header cell and a body cell per visible column" do
    render_inline(described_class.new(columns:, records:))

    expect(page).to have_css("table.index-table thead th[data-column-name='title']", text: "Title")
    expect(page).to have_css("table.index-table thead th[data-column-name='status']", text: "Status")
    expect(page).to have_css("tbody tr.body-row#row-1 td[data-column-name='title']", text: "First post")
    expect(page).to have_css("tbody tr.body-row#row-2 td[data-column-name='status']", text: "live")
  end

  it "marks the cells with the column field type" do
    render_inline(described_class.new(columns:, records:))

    expect(page).to have_css("th[data-field-type='string']")
    expect(page).to have_css("td .cell-content-wrapper[data-field-type='badge']")
  end

  it "skips columns hidden by display_if" do
    hidden = Catalyst::Models::Column.new("status", field_type: :badge, display_if: ->(_user) { false })
    render_inline(described_class.new(columns: [columns.first, hidden], records:))

    expect(page).to have_css("th", count: 1)
    expect(page).to have_no_css("[data-column-name='status']")
  end

  it "keeps non-viewable columns in the DOM hidden with d-none, like user-hidden columns" do
    not_viewable = Catalyst::Models::Column.new("status", field_type: :badge, viewable: false)
    render_inline(described_class.new(columns: [columns.first, not_viewable], records:, hidden_columns: [not_viewable]))

    expect(page).to have_css("thead th.d-none[data-column-name='status']")
    expect(page).to have_css("tbody td.d-none[data-column-name='status']")
    expect(page).to have_css("th", count: 2)
  end

  it "evaluates display_if for the viewer it is given" do
    viewer = Struct.new(:admin).new(true)
    admin_only = Catalyst::Models::Column.new("status", field_type: :badge, display_if: ->(user) { user&.admin })

    render_inline(described_class.new(columns: [columns.first, admin_only], records:))
    expect(page).to have_no_css("[data-column-name='status']")

    render_inline(described_class.new(columns: [columns.first, admin_only], records:, viewer:))
    expect(page).to have_css("th[data-column-name='status']")
  end

  it "supports dashboard-style hash columns" do
    hash_columns = [{field: :title, label: "Headline", field_type: :string}]
    render_inline(described_class.new(columns: hash_columns, records:))

    expect(page).to have_css("th", text: "Headline")
    expect(page).to have_css("td", text: "First post")
  end

  it "renders select-all and per-row checkboxes when selectable" do
    render_inline(described_class.new(columns:, records:, selectable: true, bulk_actions: true))

    expect(page).to have_css("table[data-bulk-actions='present']")
    expect(page).to have_css("th.check-box-space [data-behaviour='bulk-action-select-all']")
    expect(page).to have_css("td.check-box-space [data-behaviour='bulk-action-checkbox'][data-ar-object-id='2']")
  end

  it "marks the table selectable for export-only checkboxes, without bulk actions" do
    render_inline(described_class.new(columns:, records:, selectable: true))

    expect(page).to have_css("table[data-selectable='true']")
    expect(page).to have_css("table[data-bulk-actions='false']")
    expect(page).to have_css("td.check-box-space [data-behaviour='bulk-action-checkbox']")
  end

  it "marks the table not selectable when there is no checkbox column" do
    render_inline(described_class.new(columns:, records:))

    expect(page).to have_css("table[data-selectable='false']")
    expect(page).to have_no_css("td.check-box-space")
  end

  it "hides hidden_columns with d-none instead of dropping them" do
    render_inline(described_class.new(columns:, records:, hidden_columns: [columns.last]))

    expect(page).to have_css("th.d-none[data-column-name='status']")
    expect(page).to have_css("td.d-none[data-column-name='status']")
  end

  it "wraps the first column cell in the record_link when given one" do
    link = ->(record, _column) { "/posts/#{record.id}" }
    render_inline(described_class.new(columns:, records:, record_link: link))

    expect(page).to have_css("tr#row-1 td[data-column-name='title'] a[href='/posts/1'][data-turbo-frame='_top']", text: "First post")
    expect(page).to have_no_css("td[data-column-name='status'] a")
  end

  it "falls back to the formatted value or the href for link text" do
    link = ->(record, _column) { "/posts/#{record.id}" }
    text = ->(_record, _column) {}
    render_inline(described_class.new(columns:, records:, record_link: link, link_text: text))

    expect(page).to have_css("tr#row-1 td a[href='/posts/1']", text: "/posts/1")
  end

  it "renders the row actions column when a cm model is given" do
    # Referencing the class forces autoload so the model registers with Catalyst.
    ct_model = Catalyst::Model.find_by(name: BlogPost.name)
    render_inline(described_class.new(columns:, records:, actions_model: ct_model))

    expect(page).to have_css("th[data-field-type='action-cell-th']")
    expect(page).to have_css("td.row-action-cell .row-action-tool")
  end

  it "renders the empty message across all columns" do
    render_inline(described_class.new(columns:, records: [], selectable: true, empty_message: "No records found"))

    expect(page).to have_css("tbody td.text-center[colspan='3']", text: "No records found")
  end

  it "shows a placeholder header when there are no visible columns" do
    render_inline(described_class.new(columns: [], records: []))

    expect(page).to have_css("thead th", text: "No columns defined")
  end

  it "renders the pagination bar under the table when given one" do
    pagination = Catalyst::UI::Pagination::Component.new(pagy: Pagy.new(count: 45, page: 1, items: 20))
    render_inline(described_class.new(columns:, records:, pagination:))

    expect(page).to have_css(".table-wrapper + .pagination-bar")
    expect(page).to have_css(".pagination-bar .count-text", text: "Showing 1 to 20 out of 45")
  end

  it "renders no pagination bar when pagination is nil" do
    render_inline(described_class.new(columns:, records:))

    expect(page).to have_no_css(".pagination-bar")
  end

  context "as a form input" do
    let(:options) { {columns:, records:, input_name: "order[post_ids]"} }

    it "renders the same table with a checkbox per row that submits the row value" do
      render_inline(described_class.new(**options))

      expect(page).to have_css(".records-table-field[data-controller='table-select'] .table-wrapper table.index-table[data-bulk-actions='present']")
      expect(page).to have_css("tr.body-row#row-2 td.check-box-space input.check[type='checkbox'][name='order[post_ids][]'][value='2']")
      expect(page).to have_css("tr.body-row[data-action='click->table-select#toggle']", count: 2)
    end

    it "does not hook into the index page's bulk actions" do
      render_inline(described_class.new(**options, info_count: "2 posts found"))

      expect(page).to have_no_css("[data-behaviour='bulk-action-checkbox'], [data-behaviour='bulk-action-select-all']")
      expect(page).to have_no_css("[data-section='ct-selected-count']", visible: :all)
    end

    it "checks the selected rows" do
      render_inline(described_class.new(**options, selected: ["2"]))

      expect(page).to have_css("tr.body-row#row-2 input[value='2'][checked]")
      expect(page).to have_no_css("input[value='1'][checked]")
    end

    it "adds a select-all checkbox and a blank value so clearing the selection submits" do
      render_inline(described_class.new(**options))

      expect(page).to have_css("thead th.check-box-space input[type='checkbox'][data-table-select-target='all']")
      expect(page).to have_css("input[type='hidden'][name='order[post_ids][]'][value='']", visible: :hidden)
    end

    it "renders radio buttons for a single selection" do
      render_inline(described_class.new(**options, input_name: "order[post_id]", multiple: false, selected: 1))

      expect(page).to have_css("input.radio[type='radio'][name='order[post_id]'][value='1'][checked]")
      expect(page).to have_no_css("[data-table-select-target='all']")
      expect(page).to have_no_css("input[type='hidden']", visible: :all)
    end

    it "submits the value_method of each record" do
      render_inline(described_class.new(**options, value_method: :status, selected: ["live"]))

      expect(page).to have_css("input[value='live'][checked]")
      expect(page).to have_css("input[value='draft']")
    end

    it "disables the inputs when disabled" do
      render_inline(described_class.new(**options, disabled: true))

      expect(page).to have_css("tbody input[type='checkbox'][disabled]", count: 2)
    end

    it "passes extra input attributes through" do
      render_inline(described_class.new(**options, input_html: {class: "required", data: {ct_id: :post_ids}}))

      expect(page).to have_css("tbody input.check.required[data-ct-id='post_ids']", count: 2)
    end
  end
end
