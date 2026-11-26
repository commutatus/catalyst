require "rails_helper"

RSpec.describe Catalyst::UI::MetricCard::ComponentPreview do
  def render_example(name, **params)
    render_preview(name, from: described_class, params:)
  end

  described_class.examples.each do |example|
    it "renders the #{example} preview" do
      render_example(example)

      expect(page).to have_css(".stats-card")
    end
  end

  it "shows several cards in a dashboard grid for the sample rows" do
    render_example(:kpi_row)

    expect(page).to have_css(".cm-dashboard-page__content-container .card .stats-card", count: 4)
    expect(page).to have_css(".status-tag.cm-badge-red", count: 1)
  end

  it "shows the three alignments side by side" do
    render_example(:alignments)

    %w[left center right].each { |align| expect(page).to have_css(".cm-metric-card--#{align}") }
  end

  describe "playground" do
    it "passes the alignment to the card" do
      render_example(:playground, align: "right")

      expect(page).to have_css(".cm-metric-card--right")
    end

    it "works the change out from the previous value" do
      render_example(:playground, value: "120", previous: 100, change: nil)

      expect(page).to have_css(".status-tag.cm-badge-green", text: "↑ 20%")
    end

    it "prefers a stated change and prints text values as they are" do
      render_example(:playground, value: "$446.7K", previous: nil, change: 24.4, description: "Paid orders")

      expect(page).to have_css(".stats-count", text: "$446.7K")
      expect(page).to have_css(".status-tag", text: "↑ 24.4%")
      expect(page).to have_css(".card-description", text: "Paid orders")
    end

    it "can be shown without the dashboard card" do
      render_example(:playground, in_card: false)

      expect(page).to have_no_css(".card")
      expect(page).to have_css(".stats-card")
    end
  end
end
