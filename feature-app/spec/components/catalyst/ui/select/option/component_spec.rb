require "rails_helper"

RSpec.describe Catalyst::UI::Select::Option::Component do
  it "renders a menu item button" do
    render_inline(described_class.new(label: "Draft", value: "draft"))

    expect(page).to have_css("button.menu-item[data-bs-value='draft']", text: "Draft")
  end

  it "marks the option selected" do
    render_inline(described_class.new(label: "Draft", value: "draft", selected: true))

    expect(page).to have_css(".menu-item.selected")
  end

  it "stringifies boolean values" do
    render_inline(described_class.new(label: "No", value: false))

    expect(page).to have_css("button.menu-item[data-bs-value='false']", text: "No")
  end

  it "renders the label as a badge when given a badge_class" do
    render_inline(described_class.new(label: "Draft", value: "draft", badge_class: "ct-badge-blue"))

    expect(page).to have_css("button.menu-item[data-bs-value='draft'] .status-tag.ct-badge-blue", text: "Draft")
    expect(page).to have_no_css("button.menu-item[badge_class]")
  end

  it "stringifies non-string badge labels" do
    render_inline(described_class.new(label: 42, value: "42", badge_class: "ct-badge-blue"))

    expect(page).to have_css(".status-tag.ct-badge-blue", text: "42")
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
