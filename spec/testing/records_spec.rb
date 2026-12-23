require "rails_helper"

RSpec.describe Catalyst::Testing::Records do
  it "builds with FactoryBot when it has the factory" do
    expect(described_class.create(:leave_type)).to be_a(LeaveType).and be_persisted
  end

  it "returns nil when nothing defines the record" do
    expect(described_class.create(:no_such_record)).to be_nil
    expect(described_class.defined_for?(:no_such_record)).to be(false)
  end

  describe "in an app that uses Fabrication" do
    let(:manager) { double("Fabrication manager", empty?: true, load_definitions: nil) }
    let(:fabricate) { double("Fabricate") }

    before do
      hide_const("FactoryBot")
      stub_const("Fabrication", double("Fabrication", manager:))
      stub_const("Fabricate", fabricate)
      allow(manager).to receive(:[]) { |name| Object.new if name == :trip }
    end

    it "loads the fabricators and builds with them" do
      allow(fabricate).to receive(:create).with(:trip, {status: "open"}).and_return(:trip_record)

      expect(described_class.create(:trip, status: "open")).to eq(:trip_record)
      expect(described_class.create(:bill)).to be_nil
      expect(manager).to have_received(:load_definitions).at_least(:once)
    end

    it "lets a broken fabricator raise its own error" do
      allow(fabricate).to receive(:create).and_raise(ActiveRecord::RecordInvalid)

      expect { described_class.create(:trip) }.to raise_error(ActiveRecord::RecordInvalid)
    end
  end
end
