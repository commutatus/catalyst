require "rails_helper"

RSpec.describe Catalyst::UI::NestedFormTable::Row::Component do
  let(:record_class) do
    Struct.new(:id, :position) do
      def persisted? = id.present?
    end
  end
  let(:record) { record_class.new(7, 1) }

  # The row controls come from the catalyst helpers, which the preview controller mixes in.
  def render_row(record: self.record, **options)
    with_controller_class(ComponentPreviewController) do
      form = ActionView::Helpers::FormBuilder.new("order[items_attributes][0]", record, vc_test_controller.view_context, {})
      render_inline(described_class.new(form:, table_name: :items, **options)) { "<td class='field'>input</td>".html_safe }
    end
  end

  it "renders the field cells inside a nested-fields row" do
    render_row

    expect(page).to have_css("tr.nested-fields[data-section='draggable'][data-controller='fields'] td.field")
    expect(page).to have_css("input[type='hidden'][name='order[items_attributes][0][id]'][value='7']", visible: :hidden)
    expect(page).to have_css("td", count: 1)
  end

  it "skips the id field for a new record" do
    render_row(record: record_class.new(nil, nil))

    expect(page).to have_no_css("input[name$='[id]']", visible: :all)
  end

  it "renders a control for every allowed action" do
    render_row(action_columns: %i[position delete clone], allowed: %i[position delete clone])

    expect(page).to have_css("td.drag-handle[data-behaviour='action-icons'] i.fa-grip-dots-vertical")
    expect(page).to have_css("td.drag-handle input.hidden-position[name='order[items_attributes][0][position]']", visible: :hidden)
    expect(page).to have_css("td.item-delete-cell button[data-action='click->ct-nested-forms#remove']")
    expect(page).to have_css("td[data-section='clone-row-item'][data-table-name='items'] i[data-action='click->ct-nested-forms#clone']")
  end

  it "keeps an empty cell for an action column the row may not use" do
    render_row(action_columns: %i[position delete], allowed: [])

    expect(page).to have_css("td[data-behaviour='action-icons']", count: 2)
    expect(page).to have_no_css("td.drag-handle")
    expect(page).to have_no_css("td.item-delete-cell button")
  end

  it "renders the serial number cell after the action cells" do
    render_row(action_columns: %i[delete], allowed: %i[delete], serial_numbers: true)

    cells = page.all("tr.nested-fields > td")
    expect(cells[1]["data-ct-header"]).to eq("ct_serial_no")
    expect(cells[1]).to have_css("input[disabled][data-ct-id='ct_serial_no'][placeholder='Sl No.']")
  end

  it "rejects an unknown action column" do
    expect { described_class.new(form: nil, table_name: :items, action_columns: %i[archive]) }
      .to raise_error(ArgumentError, /action_columns must be one of/)
  end
end
