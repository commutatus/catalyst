require "rails_helper"

RSpec.describe Catalyst::UI::Select::Component do
  it "renders hidden input and toggle for a single select" do
    render_inline(described_class.new(name: "status", value: "draft",
      options: [["Draft", "draft"], ["Published", "published"]]))

    expect(page).to have_css("input[type='hidden'][name='status'][value='draft'][data-combobox-value]", visible: :all)
    toggle = page.find(".combobox-toggle")
    expect(toggle[:value]).to eq("draft")
    expect(toggle.text).to include("Draft")
    expect(page).to have_css(".menu-item[data-bs-value='published']", text: "Published")
  end

  it "renders one hidden input per selected value for multiple" do
    render_inline(described_class.new(name: "tag_ids", multiple: true, value: %w[urgent later],
      options: [["Urgent", "urgent"], ["Later", "later"], ["Important", "important"]]))

    inputs = page.all("input[type='hidden'][name='tag_ids']", visible: :all)
    expect(inputs.map { |i| i[:value] }).to eq(["", "urgent", "later"])
    expect(page).to have_css(".menu-item.selected[data-bs-value='urgent']")
    expect(page).to have_css(".menu-item.selected[data-bs-value='later']")
  end

  it "summarizes multiple selected options in the toggle" do
    render_inline(described_class.new(name: "tag_ids", multiple: true, value: %w[urgent later],
      options: [["Urgent", "urgent"], ["Later", "later"], ["Important", "important"]]))

    expect(page).to have_css(".combobox-toggle .combobox-value", text: "2 selected")
  end

  it "shows the placeholder when nothing is selected" do
    render_inline(described_class.new(name: "status", placeholder: "Pick one",
      include_blank: true, options: [["Draft", "draft"]]))

    expect(page).to have_css(".combobox-toggle .combobox-placeholder", text: "Pick one")
    expect(page).to have_css(".menu-item[data-bs-value='']", text: "Pick one")
  end

  it "omits the blank menu item when include_blank is false" do
    render_inline(described_class.new(name: "conjunction", value: "and",
      include_blank: false, options: [["And", "and"], ["Or", "or"]]))

    expect(page).to have_no_css(".menu-item[data-bs-value='']")
    expect(page).to have_css(".menu-item[data-bs-value='and']", text: "And")
  end

  it "stringifies boolean option values" do
    render_inline(described_class.new(name: "active", value: false,
      options: [["Yes", true], ["No", false]]))

    expect(page).to have_css("input[type='hidden'][name='active'][value='false'][data-combobox-value]", visible: :all)
    expect(page.find(".combobox-toggle")[:value]).to eq("false")
    expect(page).to have_css(".menu-item[data-bs-value='true']", text: "Yes")
    expect(page).to have_css(".menu-item.selected[data-bs-value='false']", text: "No")
  end

  it "stringifies boolean option values in multiple-select pills" do
    render_inline(described_class.new(name: "active", value: [false], multiple: true,
      options: [["Yes", true], ["No", false]]))

    expect(page).to have_css("input[type='hidden'][name='active'][value='false'][data-combobox-value]", visible: :all)
    expect(page).to have_css(".ct-combobox-pills .chip[data-bs-value='false']", text: "No")
  end

  it "renders per-option html attributes" do
    render_inline(described_class.new(name: "sort", value: "name",
      options: [["Name", "name", {data: {sort_datatype: "string"}}]]))

    expect(page).to have_css(".menu-item[data-bs-value='name'][data-sort-datatype='string']")
  end

  it "merges flat data-* and non-data option attributes" do
    render_inline(described_class.new(name: "sort", value: "name",
      options: [["Name", "name", {"data-sort-datatype" => "string", "disabled" => true}]]))

    expect(page).to have_css(".menu-item[data-bs-value='name'][data-sort-datatype='string'][disabled]")
  end

  it "renders a hidden option template for client-side additions" do
    render_inline(described_class.new(name: "status", options: [["Draft", "draft"]]))

    expect(page).to have_css(".menu template[data-combobox-option]", visible: :all)
  end

  it "renders a loading options container for remote option fetching" do
    render_inline(described_class.new(name: "status", options: [],
      data: {controller: "select", select_fetch_url_value: "/catalyst/fetch_options?config=x"}))

    expect(page).to have_css(".menu .combobox-options .ct-loading", visible: :all)
  end

  it "renders no options container for static options" do
    render_inline(described_class.new(name: "status", options: [["Draft", "draft"]]))

    expect(page).to have_no_css(".combobox-options", visible: :all)
  end

  it "renders the playground preview" do
    render_preview(:playground)

    expect(page).to have_css(".ct-combobox .combobox-toggle")
  end
end
