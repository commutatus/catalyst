require "rails_helper"

RSpec.describe "Table select form input", type: :system do
  let(:preview) { "/rails/view_components/catalyst/ui/table_select/component/default" }

  it "toggles a row's checkbox when the row is clicked and counts the selection" do
    visit preview

    row = find("tr.body-row", text: "Quarterly report")
    expect(row).to have_no_css("input:checked")
    expect(page).to have_css(".table-selected-count", text: "1 selected")

    row.find("td", text: "Quarterly report").click
    expect(row).to have_css("input[type='checkbox']:checked")
    expect(page).to have_css("tbody input[type='checkbox']:checked", count: 2)
    expect(page).to have_css(".table-selected-count", text: "2 selected")

    row.find("td", text: "Quarterly report").click
    expect(row).to have_no_css("input:checked")
    expect(page).to have_css("tbody input[type='checkbox']:checked", count: 1)
  end

  it "selects and clears every row from the header checkbox" do
    visit preview

    find("thead input[data-table-select-target='all']").click
    expect(page).to have_no_css("tbody input[type='checkbox']:checked")
    expect(page).to have_no_css(".table-selected-count")

    find("thead input[data-table-select-target='all']").click
    expect(page).to have_css("tbody input[type='checkbox']:checked", count: 3)
  end

  it "clears the page when the header checkbox is partly checked" do
    visit preview

    header = find("thead input[data-table-select-target='all']")
    expect(header.evaluate_script("this.indeterminate")).to be(true)

    header.click
    expect(page).to have_no_css("tbody input[type='checkbox']:checked")
    expect(header.evaluate_script("this.indeterminate")).to be(false)
  end
end
