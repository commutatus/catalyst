require "rails_helper"

RSpec.describe Catalyst::Actions::History do
  describe "#call" do
    let(:record) { double("record") }
    let(:scoped_model) { double("policy-scoped model") }

    before do
      allow(Catalyst::Authorization).to receive(:authorize!).with("Catalyst::FileExport", Catalyst::FileExport, :show)
      allow(Catalyst::Authorization).to receive(:policy_scope).with("Catalyst::FileExport", :show).and_return(scoped_model)
    end

    it "fetches the requested record through the show permission's scope" do
      expect(scoped_model).to receive(:find).with("42").and_return(record)

      expect(build_service(id: "42").call.ar_object).to eq(record)
    end

    it "raises when the requested record cannot be found" do
      allow(scoped_model).to receive(:find).with("missing").and_raise(ActiveRecord::RecordNotFound)

      expect { build_service(id: "missing").call }.to raise_error(ActiveRecord::RecordNotFound)
    end

    def build_service(id:)
      controller = Object.new
      controller.instance_variable_set(:@model, double(name: "Catalyst::FileExport", ar_model: Catalyst::FileExport))
      service = described_class.new(action: double(name: "history"), ar_model: Catalyst::FileExport, params: {id:}, controller:)
      allow(service).to receive(:prepare_resource) { |ar_object| controller.instance_variable_set(:@ar_object, ar_object) }
      service
    end
  end
end
