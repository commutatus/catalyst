require "rails_helper"

RSpec.describe Catalyst::UI::EmptyState::Component do
  it "renders the icon, title and description" do
    render_inline(described_class.new(title: "No Record Added Yet", description: "Create one to see it here.", icon: "fa-regular fa-lock"))

    expect(page).to have_css(".empty-state-container .empty-state-icon i.fa-regular.fa-lock")
    expect(page).to have_css(".empty-state-content h3.empty-state-title", text: "No Record Added Yet")
    expect(page).to have_css(".empty-state-content p.empty-state-description", text: "Create one to see it here.")
  end

  it "renders actions only when given" do
    render_inline(described_class.new(title: "Empty"))

    expect(page).to have_no_css(".empty-state-actions")
    expect(page).to have_no_css(".empty-state-description")

    render_inline(described_class.new(title: "Empty")) { |state| state.with_actions { "Add" } }

    expect(page).to have_css(".empty-state-actions", text: "Add")
  end

  it "merges extra attributes onto the container" do
    render_inline(described_class.new(title: "Empty", class: "custom", data: {section: "x"}))

    expect(page).to have_css(".empty-state-container.custom[data-section='x']")
  end

  it "renders the playground preview" do
    render_preview(:playground)

    expect(page).to have_css(".empty-state-container .empty-state-actions")
  end
end
