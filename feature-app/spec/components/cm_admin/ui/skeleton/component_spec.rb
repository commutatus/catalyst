require "rails_helper"

RSpec.describe CmAdmin::UI::Skeleton::Component do
  it "renders three placeholder lines" do
    render_inline(described_class.new)

    expect(page).to have_css(".cm-dashboard-skeleton[role='status']", count: 1)
    expect(page).to have_css(".cm-dashboard-skeleton__line", count: 3)
  end

  it "appends extra classes and attributes" do
    render_inline(described_class.new(class: "widget-skeleton", data: {test: "1"}))

    expect(page).to have_css(".cm-dashboard-skeleton.widget-skeleton[data-test='1']")
  end
end
