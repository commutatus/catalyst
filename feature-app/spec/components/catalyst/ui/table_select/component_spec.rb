require "rails_helper"

RSpec.describe Catalyst::UI::TableSelect::Component do
  let(:row_class) { Struct.new(:id, :title) }
  let(:records) { [row_class.new(1, "First post"), row_class.new(2, "Second post")] }
  let(:columns) { [Catalyst::Models::Column.new("title", field_type: :string)] }
  let(:options) { {input_name: "order[post_ids]", columns:, records:} }

  it "renders the records table inline with the table-select controller" do
    render_inline(described_class.new(**options, selected: [2]))

    expect(page).to have_css(".records-table-field[data-controller='table-select'] .table-wrapper table.index-table")
    expect(page).to have_css("tbody input[name='order[post_ids][]'][value='2'][checked]")
    expect(page).to have_no_css("turbo-frame, input[type='search']")
  end

  it "ignores the blank value a re-rendered form posts back" do
    render_inline(described_class.new(**options, selected: [""], fetch_url: "/catalyst/fetch_options?config=x"))

    expect(page).to have_no_css("[data-table-select-target='selection'] input", visible: :all)
  end

  it "submits a blank value so clearing every row empties the attribute" do
    render_inline(described_class.new(**options))

    expect(page).to have_css("input[type='hidden'][name='order[post_ids][]'][value='']", visible: :hidden)
  end

  it "renders a selected count for the controller to fill" do
    render_inline(described_class.new(**options))

    expect(page).to have_css(".table-select-toolbar p.table-selected-count.hidden[data-table-select-target='count']",
      visible: :all)
  end

  context "with a fetch_url" do
    let(:remote) do
      described_class.new(**options, selected: [3, 4], fetch_url: "/catalyst/fetch_options?config=x",
        dependent_fields: {"status" => "order[status]"})
    end

    it "loads the rows into a turbo frame instead of rendering the records" do
      render_inline(remote)

      expect(page).to have_css("turbo-frame#order_post_ids_table_select[data-table-select-target='frame'] .ct-loading")
      expect(page).to have_no_css("tbody tr.body-row")
    end

    it "renders the index search box" do
      render_inline(remote)

      expect(page).to have_css(".filter-search .input-group input[type='search'][data-table-select-target='search']")
    end

    it "keeps the selected values as hidden inputs until their rows load" do
      render_inline(remote)

      expect(page).to have_css("[data-table-select-target='selection'] input[type='hidden'][name='order[post_ids][]']",
        count: 2, visible: :hidden)
    end

    it "hands the fetch url, input name and dependent fields to the controller" do
      render_inline(remote)

      field = page.find(".records-table-field")
      expect(field["data-table-select-fetch-url-value"]).to eq("/catalyst/fetch_options?config=x")
      expect(field["data-table-select-name-value"]).to eq("order[post_ids][]")
      expect(JSON.parse(field["data-table-select-dependent-fields-value"])).to eq("status" => "order[status]")
    end
  end
end
