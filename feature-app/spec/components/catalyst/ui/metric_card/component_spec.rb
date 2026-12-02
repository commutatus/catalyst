require "rails_helper"

RSpec.describe Catalyst::UI::MetricCard::Component do
  it "shows the title and the value with thousands separators" do
    render_inline(described_class.new(value: 16_431, title: "Page views"))

    expect(page).to have_css(".stats-card .stats-heading", text: "Page views")
    expect(page).to have_css(".stats-count", text: "16,431")
    expect(page).to have_no_css(".status-tag")
    expect(page).to have_no_css(".ct-metric-card__comparison")
  end

  it "works out a rise against the previous value" do
    render_inline(described_class.new(value: 16_431, previous: 14_226))

    expect(page).to have_css(".status-tag.ct-badge-green", text: "↑ 15.5%")
    expect(page).to have_css(".ct-metric-card__comparison", text: "vs. 14,226 last period")
  end

  it "shows a fall in red" do
    render_inline(described_class.new(value: 2_832, previous: 3_164, period: "last week"))

    expect(page).to have_css(".status-tag.ct-badge-red", text: "↓ 10.5%")
    expect(page).to have_css(".ct-metric-card__comparison", text: "vs. 3,164 last week")
  end

  it "accepts a stated change without a previous value" do
    render_inline(described_class.new(value: 68, change: 4))

    expect(page).to have_css(".status-tag.ct-badge-green", text: "↑ 4%")
    expect(page).to have_no_css(".ct-metric-card__comparison")
  end

  it "shows no badge when the previous value is zero" do
    render_inline(described_class.new(value: 5, previous: 0))

    expect(page).to have_no_css(".status-tag")
    expect(page).to have_css(".ct-metric-card__comparison", text: "vs. 0 last period")
  end

  it "shows a plain percentage with no arrow when the change is zero" do
    render_inline(described_class.new(value: 100, previous: 100))

    expect(page).to have_css(".status-tag.ct-badge-gray", text: "0%")
  end

  it "aligns to the left unless told otherwise" do
    render_inline(described_class.new(value: 1))

    expect(page).to have_css(".ct-metric-card.ct-metric-card--left")
  end

  %i[left center right].each do |align|
    it "can be aligned #{align}" do
      render_inline(described_class.new(value: 1, align:))

      expect(page).to have_css(".ct-metric-card.ct-metric-card--#{align}")
    end
  end

  it "rejects an alignment that does not exist" do
    expect { described_class.new(value: 1, align: :middle) }.to raise_error(ArgumentError, /align must be one of :left, :center, :right/)
  end

  it "prints a value that is not a number as it is" do
    render_inline(described_class.new(value: "4h 12m", description: "Median response time"))

    expect(page).to have_css(".stats-count", text: "4h 12m")
    expect(page).to have_css(".card-description", text: "Median response time")
  end
end
