require "rails_helper"
require CmAdmin::Engine.root.join("deploy-config/.hatchbox/lib/config")

RSpec.describe Hatchbox::Config do
  def with_env(vars)
    previous = vars.to_h { |key, _| [key, ENV[key]] }
    vars.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
    yield
  ensure
    previous.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  before do
    %w[APP_NAME HATCHBOX_APP_ID LOG_ID APP_URL SLACK_WEBHOOK_URL DEPLOYMENT_ALERTS].each { |key| ENV.delete(key) }
  end

  describe ".app_name" do
    it "reads APP_NAME" do
      with_env("APP_NAME" => "Uddhava Staging") do
        expect(described_class.app_name).to eq("Uddhava Staging")
      end
    end

    it "is nil when APP_NAME is unset" do
      expect(described_class.app_name).to be_nil
    end
  end

  describe ".hatchbox_app_id" do
    it "reads HATCHBOX_APP_ID" do
      with_env("HATCHBOX_APP_ID" => "42") do
        expect(described_class.hatchbox_app_id).to eq("42")
      end
    end
  end

  describe ".hatchbox_logs_url" do
    it "builds the logs URL from HATCHBOX_APP_ID and LOG_ID" do
      with_env("HATCHBOX_APP_ID" => "42", "LOG_ID" => "abc123") do
        expect(described_class.hatchbox_logs_url).to eq("https://app.hatchbox.io/apps/42/logs/abc123")
      end
    end
  end

  describe ".app_url" do
    it "is nil when APP_URL is unset" do
      expect(described_class.app_url).to be_nil
    end

    it "is nil when APP_URL is empty" do
      with_env("APP_URL" => "") do
        expect(described_class.app_url).to be_nil
      end
    end

    it "keeps a full URL as-is" do
      with_env("APP_URL" => "https://myapp-staging.com") do
        expect(described_class.app_url).to eq("https://myapp-staging.com")
      end
    end

    it "normalises a host without a scheme" do
      with_env("APP_URL" => "errors-staging.betterplatforms.dev") do
        expect(described_class.app_url).to eq("https://errors-staging.betterplatforms.dev")
      end
    end

    it "raises when the value is not a valid URL" do
      with_env("APP_URL" => "not a url") do
        expect { described_class.app_url }.to raise_error(/APP_URL is not configured properly/)
      end
    end
  end

  describe ".slack_webhook" do
    it "reads SLACK_WEBHOOK_URL" do
      with_env("SLACK_WEBHOOK_URL" => "https://hooks.slack.com/services/T000/B000/XXXX") do
        expect(described_class.slack_webhook).to eq("https://hooks.slack.com/services/T000/B000/XXXX")
      end
    end
  end

  describe ".deployment_alerts?" do
    it "is true by default" do
      expect(described_class.deployment_alerts?).to be(true)
    end

    it "is false when DEPLOYMENT_ALERTS is set to false" do
      with_env("DEPLOYMENT_ALERTS" => "false") do
        expect(described_class.deployment_alerts?).to be(false)
      end
    end
  end
end
