require "rails_helper"

RSpec.describe Catalyst::UI::Skeleton::Component do
  it "renders three placeholder lines" do
    render_inline(described_class.new)

    expect(page).to have_css(".ct-dashboard-skeleton[role='status']", count: 1)
    expect(page).to have_css(".ct-dashboard-skeleton__line", count: 3)
  end

  it "appends extra classes and attributes" do
    render_inline(described_class.new(class: "widget-skeleton", data: {test: "1"}))

    expect(page).to have_css(".ct-dashboard-skeleton.widget-skeleton[data-test='1']")
  end
end
