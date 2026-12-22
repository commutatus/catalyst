require "rails_helper"

RSpec.describe SlackService do
  let(:http) { instance_double(Net::HTTP, "use_ssl=": true) }

  before { allow(Net::HTTP).to receive(:new).and_return(http) }

  it "posts to a Slack webhook without logging the response body" do
    allow(http).to receive(:request).and_return(double(code: "500", body: "internal detail"))
    allow(Rails.logger).to receive(:error)

    described_class.send_notification("https://hooks.slack.com/services/T000/B000/abc123", {text: "Hi"})

    expect(Rails.logger).to have_received(:error).with("Slack notification failed with status 500")
  end

  it "doesn't call a saved URL that isn't a Slack webhook" do
    described_class.send_notification("http://127.0.0.1:9200/", {text: "Hi"})

    expect(Net::HTTP).not_to have_received(:new)
  end
end
