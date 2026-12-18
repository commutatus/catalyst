require "rails_helper"

RSpec.describe Catalyst::UI::Drawer::Component do
  it "renders a labelled Bootstrap drawer with a close button" do
    render_inline(described_class.new(id: "ct-drawer", title: "New Blog")) { "Form" }

    expect(page).to have_css("dialog.drawer.drawer-end.ct-drawer#ct-drawer[aria-labelledby='ct-drawer-title']", visible: :all)
    expect(page).to have_css(".drawer-btn-group button.drawer-nav-btn[data-bs-dismiss='drawer']", visible: :all)
    expect(page).to have_css(".drawer-header h4#ct-drawer-title", text: "New Blog", visible: :all)
    expect(page).to have_css(".drawer-body", text: "Form", visible: :all)
  end

  it "keeps the title heading when no title is given" do
    render_inline(described_class.new(id: "d"))

    expect(page).to have_css(".drawer-header h4#d-title", visible: :all)
  end

  it "merges extra attributes onto the drawer" do
    render_inline(described_class.new(id: "d", placement: :start, class: "custom", data: {behavior: "ct-drawer"}))

    expect(page).to have_css("dialog.drawer.drawer-start.ct-drawer.custom[data-behavior='ct-drawer']", visible: :all)
  end

  it "merges body attributes onto the drawer body" do
    render_inline(described_class.new(id: "d", body_attrs: {id: "d-body", class: "custom"})) { "Form" }

    expect(page).to have_css(".drawer-body.custom#d-body", text: "Form", visible: :all)
  end

  it "rejects an unknown placement" do
    expect { described_class.new(id: "d", placement: :top) }.to raise_error(ArgumentError, /placement/)
  end

  it "renders the playground preview" do
    render_preview(:playground)

    expect(page).to have_css("dialog.drawer[open] .drawer-body", visible: :all)
  end
end
