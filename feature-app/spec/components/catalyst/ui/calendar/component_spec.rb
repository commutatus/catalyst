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

  it "stretches a multi-day event across the days it covers" do
    render_example(:month)

    expect(page).to have_css(".ct-calendar__grid .ct-calendar__bar", text: "Rian", count: 1)
    expect(page).to have_css(".ct-calendar__bar[style*='grid-column: 4 / 7'][style*='--lane: 0']", text: "Rian")
    expect(page).to have_css(".ct-calendar__bar[aria-label='Rian, 3 Dec – 5 Dec 2026']")
  end

  it "splits a multi-week event into one bar per week row" do
    render_example(:month)

    expect(page).to have_css(".ct-calendar__grid .ct-calendar__bar", text: "Venky", count: 2)
  end

  it "squares off the ends of a bar that carries on into the next or previous week" do
    render_example(:month)

    expect(page).to have_css(".ct-calendar__bar--continues-after:not(.ct-calendar__bar--continues-before)", text: "Venky")
    expect(page).to have_css(".ct-calendar__bar--continues-before:not(.ct-calendar__bar--continues-after)", text: "Venky")
    expect(page).to have_no_css(".ct-calendar__bar[class*='--continues']", text: "Rian")
  end

  it "gives the longer of two bars starting the same day the higher lane" do
    render_example(:crowded_week)

    expect(page).to have_css(".ct-calendar__bar[style*='grid-column: 2 / 8'][style*='--lane: 2']", text: "Person 6")
    expect(page).to have_no_css(".ct-calendar__grid .ct-calendar__bar", text: "Person 2")
  end

  it "still lists a multi-day event on every day it covers in the agenda" do
    render_example(:month)

    expect(page).to have_css(".ct-calendar__agenda .ct-calendar__event", text: "Rian", count: 3)
  end

  it "links a busy day's +N more to that day" do
    render_example(:month)

    expect(page).to have_link("+2 more", href: "#2026-12-10")
  end

  it "draws at most three lanes of bars in a crowded week" do
    render_example(:crowded_week)

    lanes = page.all(".ct-calendar__grid .ct-calendar__bar").map { |bar| bar[:style][/--lane: (\d+)/, 1].to_i }
    expect(lanes.max).to eq(2)
    expect(page).to have_no_css(".ct-calendar__grid .ct-calendar__bar", text: "Person 3")
  end

  it "counts hidden bars and chips in a crowded day's +N more" do
    render_example(:crowded_week)

    expect(page).to have_link("+5 more", href: "#2026-12-23")
    expect(page).to have_no_css(".ct-calendar__grid .ct-calendar__event", text: "Day off")
  end

  it "says so when nothing is scheduled" do
    render_example(:empty_month)

    expect(page).to have_css(".ct-calendar__empty", text: "Nothing scheduled this month.")
  end
end

RSpec.describe Catalyst::UI::Calendar::Component::Event do
  it "clamps an end before the start to a single-day event" do
    event = described_class.new(title: "T", url: "/", starts_on: Date.new(2026, 12, 10), ends_on: Date.new(2026, 12, 5))

    expect(event.ends_on).to eq(event.starts_on)
    expect(event).not_to be_spanning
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
