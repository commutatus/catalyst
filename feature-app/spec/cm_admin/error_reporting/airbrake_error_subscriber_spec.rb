require "rails_helper"

RSpec.describe Catalyst::AirbrakeErrorSubscriber do
  def airbrake_subscribers
    Rails.error.instance_variable_get(:@subscribers).grep(described_class)
  end

  describe "#report" do
    let(:error) { StandardError.new("boom") }

    it "forwards Catalyst errors to Airbrake with their context" do
      allow(Airbrake).to receive(:notify)

      described_class.new.report(error, handled: true, severity: :warning, context: {params: {id: 1}}, source: "catalyst")

      expect(Airbrake).to have_received(:notify).with(error, {params: {id: 1}})
    end

    it "ignores errors reported by other sources" do
      allow(Airbrake).to receive(:notify)

      described_class.new.report(error, handled: false, severity: :error, context: {}, source: "application.action_dispatch")

      expect(Airbrake).not_to have_received(:notify)
    end

    it "accepts keywords added by later Rails versions" do
      allow(Airbrake).to receive(:notify)

      expect {
        described_class.new.report(error, handled: true, severity: :warning, context: {}, source: "catalyst", future: true)
      }.not_to raise_error
    end

    it "receives Rails.error reports end to end" do
      allow(Airbrake).to receive(:notify)

      Rails.error.report(error, handled: true, source: "catalyst", context: {model: "User"})

      expect(Airbrake).to have_received(:notify).with(error, hash_including(model: "User")).once
    end
  end

  describe ".register_if_airbrake_loaded!" do
    around do |example|
      example.run
    ensure
      described_class.register_if_airbrake_loaded!
    end

    before { Rails.error.unsubscribe(described_class) }

    it "subscribes when Airbrake is defined" do
      described_class.register_if_airbrake_loaded!

      expect(airbrake_subscribers.size).to eq(1)
    end

    it "subscribes only once when called repeatedly" do
      3.times { described_class.register_if_airbrake_loaded! }

      expect(airbrake_subscribers.size).to eq(1)
    end

    it "does not subscribe when Airbrake is not defined" do
      hide_const("Airbrake")

      described_class.register_if_airbrake_loaded!

      expect(airbrake_subscribers).to be_empty
    end
  end

  it "is registered when the app boots with Airbrake" do
    expect(airbrake_subscribers.size).to eq(1)
  end
end
