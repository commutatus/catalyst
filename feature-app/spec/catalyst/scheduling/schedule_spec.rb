require "rails_helper"

RSpec.describe Catalyst::Scheduling::Schedule do
  it "finds the next run in the schedule's own time zone" do
    schedule = described_class.new("0 9 * * 4", "Asia/Kolkata")

    next_run = schedule.next_time(Time.utc(2026, 12, 7, 0, 0))

    expect(next_run.in_time_zone("Asia/Kolkata")).to eq(Time.find_zone("Asia/Kolkata").local(2026, 12, 10, 9, 0))
  end

  it "accepts Rails time zone names" do
    expect(described_class.new("0 9 * * 4", "Chennai")).to be_valid
  end

  it "lists upcoming runs" do
    times = described_class.new("0 9 * * 4", "UTC").upcoming(3, Time.utc(2026, 12, 7))

    expect(times.map(&:to_date)).to eq([Date.new(2026, 12, 10), Date.new(2026, 12, 17), Date.new(2026, 12, 24)])
  end

  it "expands presets" do
    expect(described_class.new("@weekly", "UTC")).to be_valid
  end

  it "rejects unknown time zones" do
    expect(described_class.new("0 9 * * 4", "Mars/Olympus").errors).to include(/time zone "Mars\/Olympus" is not recognised/)
  end

  it "rejects expressions that are not five fields" do
    expect(described_class.new("0 0 9 * * 4", "UTC").errors).to include(/five-field cron expression/)
    expect(described_class.new("every thursday", "UTC")).not_to be_valid
  end

  it "allows every minute when there is no minimum interval" do
    expect(described_class.new("* * * * *", "UTC")).to be_valid
  end

  it "rejects schedules more frequent than a given minimum interval" do
    expect(described_class.new("*/15 * * * *", "UTC", min_interval: 1.hour).errors)
      .to include(/must not run more often than every 1 hour/)
  end

  it "has no next time when invalid" do
    expect(described_class.new("nope", "UTC").next_time).to be_nil
  end
end
