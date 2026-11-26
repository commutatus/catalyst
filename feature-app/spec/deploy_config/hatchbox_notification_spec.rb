require "rails_helper"
require CmAdmin::Engine.root.join("deploy-config/.hatchbox/lib/hatchbox_notification")

RSpec.describe Hatchbox::Notification do
  def with_env(vars)
    previous = vars.to_h { |key, _| [key, ENV[key]] }
    vars.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
    yield
  ensure
    previous.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  def stub_slack_webhook
    slack_http = instance_double(Net::HTTP)
    allow(slack_http).to receive(:use_ssl=)
    allow(slack_http).to receive(:open_timeout=)
    allow(slack_http).to receive(:read_timeout=)
    allow(slack_http).to receive(:request).and_return(Net::HTTPSuccess.new("1.1", "200", "OK"))
    allow(Net::HTTP).to receive(:new).and_return(slack_http)
  end

  let(:captured_requests) { [] }

  before do
    allow(described_class).to receive(:warn)
    allow(Net::HTTP::Post).to receive(:new).and_wrap_original do |original, uri_or_path, headers|
      original.call(uri_or_path, headers).tap { |request| captured_requests << request }
    end
    %w[APP_NAME APP_URL HATCHBOX_APP_ID LOG_ID SLACK_WEBHOOK_URL DEPLOYMENT_ALERTS HATCHBOX_EVENT_TYPE].each { |key| ENV.delete(key) }
  end

  it "sends the notification with a normalised APP_URL button" do
    stub_slack_webhook
    with_env(
      "APP_NAME" => "Test App",
      "APP_URL" => "errors-staging.betterplatforms.dev",
      "HATCHBOX_APP_ID" => "42",
      "LOG_ID" => "abc",
      "SLACK_WEBHOOK_URL" => "https://hooks.slack.com/services/T000/B000/XXXX"
    ) do
      described_class.run("post_deploy")
    end

    body = JSON.parse(captured_requests.first.body)
    button = body["blocks"].find { |block| block["type"] == "actions" }["elements"]
      .find { |element| element["text"]["text"] == "View Application" }
    expect(button["url"]).to eq("https://errors-staging.betterplatforms.dev")
  end

  it "posts the error to Slack when a config value is not valid" do
    stub_slack_webhook
    with_env(
      "APP_NAME" => "Test App",
      "APP_URL" => "not a url",
      "SLACK_WEBHOOK_URL" => "https://hooks.slack.com/services/T000/B000/XXXX"
    ) do
      described_class.run("post_deploy")
    end

    expect(captured_requests.size).to eq(1)
    expect(JSON.parse(captured_requests.first.body)["text"]).to include("APP_URL is not configured properly")
  end

  it "does nothing when deployment alerts are disabled" do
    with_env("DEPLOYMENT_ALERTS" => "false", "APP_URL" => "not a url") do
      described_class.run("post_deploy")
    end

    expect(captured_requests).to be_empty
  end
end
