require "rails_helper"

RSpec.describe Catalyst::Notifiable do
  def value_errors(value, notification_type: "slack_webhook")
    described_class.new(notification_type:, value:).tap(&:validate).errors[:value]
  end

  it "accepts a Slack incoming webhook" do
    expect(value_errors("https://hooks.slack.com/services/T000/B000/abc123")).to be_empty
  end

  it "rejects any other URL" do
    ["http://127.0.0.1:9200/", "https://example.com/services/T000/B000/abc123",
      "https://hooks.slack.com.example.com/services/T000/B000/abc123",
      "https://hooks.slack.com/services/T000/B000/abc123\nhttp://127.0.0.1/"].each do |url|
      expect(value_errors(url)).to include(a_string_including("Slack webhook URL")), url
    end
  end

  it "reports a missing value instead of raising" do
    expect(value_errors(nil)).to include("can't be blank")
    expect(value_errors(nil, notification_type: "email")).to include("can't be blank")
  end
end
