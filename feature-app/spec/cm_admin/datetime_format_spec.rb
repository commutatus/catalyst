require "rails_helper"

RSpec.describe "datetime display format" do
  describe CmAdmin::Configuration do
    it "defaults to strftime date and date-time formats" do
      config = described_class.new
      expect(config.display_date_format).to eq("%b %-d, %Y")
      expect(config.display_datetime_format).to eq("%b %-d, %Y, %-l:%M %p")
    end
  end

  describe CmAdmin::Models::FormField do
    it "has no datetime_format by default" do
      expect(described_class.new(:starts_at, :date_time).datetime_format).to be_nil
    end

    it "takes a datetime_format" do
      expect(described_class.new(:starts_at, :date_time, datetime_format: "%d/%m/%Y %H:%M").datetime_format).to eq("%d/%m/%Y %H:%M")
    end
  end
end
