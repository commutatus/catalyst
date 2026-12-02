require "rails_helper"

RSpec.describe Catalyst::UI::Calendar::Component, type: :component do
  def render_example(name)
    render_preview(name, from: Catalyst::UI::Calendar::ComponentPreview)
  end

  it "draws whole weeks around the month" do
    render_example(:month)

    expect(page).to have_css(".ct-calendar__grid[aria-label='December 2026']")
    expect(page).to have_css(".ct-calendar__week .ct-calendar__day", count: page.all(".ct-calendar__week").size * 7)
    expect(page).to have_css(".ct-calendar__day--outside")
  end

  it "fills the month into the navigation links" do
    render_example(:month)

    expect(page).to have_link(href: "#2026-11")
    expect(page).to have_link(href: "#2027-01")
  end

  it "shows a multi-day event on every day it covers" do
    render_example(:month)

    expect(page).to have_css(".ct-calendar__grid .ct-calendar__event", text: "Rian", count: 3)
  end

  it "links a busy day's +N more to that day" do
    render_example(:month)

    expect(page).to have_link("+2 more", href: "#2026-12-10")
  end

  it "says so when nothing is scheduled" do
    render_example(:empty_month)

    expect(page).to have_css(".ct-calendar__empty", text: "Nothing scheduled this month.")
  end
end

RSpec.describe Catalyst::Models::CalendarMonth do
  it "falls back to the current month for a missing or malformed param" do
    expect(described_class.new("not-a-month").first_day).to eq(Date.current.beginning_of_month)
  end

  it "starts and ends the grid on whole weeks" do
    range = described_class.new("2026-12").visible_range

    expect(range.first).to eq(Date.new(2026, 11, 30))
    expect(range.last).to eq(Date.new(2027, 1, 3))
  end
end
