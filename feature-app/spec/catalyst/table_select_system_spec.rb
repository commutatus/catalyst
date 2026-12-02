require "rails_helper"

RSpec.describe "Records table form input", type: :system do
  let(:preview) { "/rails/view_components/catalyst/ui/records_table/component" }

  it "toggles a row's checkbox when the row is clicked" do
    visit "#{preview}/form_input"

    row = find("tr.body-row", text: "Quarterly report")
    expect(row).to have_no_css("input:checked")

    row.find("td", text: "Quarterly report").click
    expect(row).to have_css("input[type='checkbox']:checked")
    expect(page).to have_css("tbody input[type='checkbox']:checked", count: 2)

    row.find("td", text: "Quarterly report").click
    expect(row).to have_no_css("input:checked")
    expect(page).to have_css("tbody input[type='checkbox']:checked", count: 1)
  end

  it "selects and clears every row from the header checkbox" do
    visit "#{preview}/form_input"

    find("thead input[data-table-select-target='all']").click
    expect(page).to have_css("tbody input[type='checkbox']:checked", count: 3)

    find("thead input[data-table-select-target='all']").click
    expect(page).to have_no_css("tbody input[type='checkbox']:checked")
  end

  it "keeps a single row selected with radio buttons" do
    visit "#{preview}/form_input_single_selection"

    find("tr.body-row", text: "Quarterly report").find("td", text: "Quarterly report").click
    find("tr.body-row", text: "Archived memo").find("td", text: "Archived memo").click

    expect(page).to have_css("tbody input[type='radio']:checked", count: 1)
    expect(find("tr.body-row", text: "Archived memo")).to have_css("input[type='radio']:checked")
  end
end
