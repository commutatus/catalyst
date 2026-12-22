require "rails_helper"

RSpec.describe Catalyst::UI::Select::Option::Component do
  it "renders a menu item button" do
    render_inline(described_class.new(label: "Draft", value: "draft"))

    expect(page).to have_css("button.menu-item[data-bs-value='draft']", text: "Draft")
  end

  it "escapes the label" do
    render_inline(described_class.new(label: '<img src="x">', value: "1"))

    expect(page).to have_css("button.menu-item", text: '<img src="x">').and have_no_css("img")
  end

  it "keeps a label built with tag helpers" do
    render_inline(described_class.new(label: ActionController::Base.helpers.tag.i(class: "fa"), value: "1"))

    expect(page).to have_css("button.menu-item i.fa")
  end

  it "marks the option selected" do
    render_inline(described_class.new(label: "Draft", value: "draft", selected: true))

    expect(page).to have_css(".menu-item.selected")
  end

  it "stringifies boolean values" do
    render_inline(described_class.new(label: "No", value: false))

    expect(page).to have_css("button.menu-item[data-bs-value='false']", text: "No")
  end

  it "renders the check icon only for multiple selects" do
    render_inline(described_class.new(label: "Draft", value: "draft", multiple: true))

    expect(page).to have_css(".menu-item-check")
  end

  it "passes through option html attributes" do
    render_inline(described_class.new(label: "Name", value: "name",
      data: {sort_datatype: "string"}, disabled: true))

    expect(page).to have_css(".menu-item[data-sort-datatype='string'][disabled]")
  end

  it "accepts flat data-* attribute keys" do
    render_inline(described_class.new(label: "Name", value: "name",
      **{"data-display-name" => "Name"}))

    expect(page).to have_css(".menu-item[data-display-name='Name']")
  end
end
