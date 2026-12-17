require "rails_helper"

RSpec.describe Catalyst::Actions::History do
  describe "#call" do
    let(:user) { double("user") }
    let(:record) { double("record") }
    let(:scoped_model) { double("policy-scoped model") }
    let(:policy_scope) { double("policy scope", resolve: scoped_model) }
    let(:scope_class) { double("show policy scope class") }

    before do
      allow(Current).to receive(:user).and_return(user)
      allow(scope_class).to receive(:new).with(user, Catalyst::FileExport).and_return(policy_scope)
      stub_const("Catalyst::CtFileExportPolicyShowScope", scope_class)
    end

    it "fetches the requested record through the show policy scope" do
      expect(scoped_model).to receive(:find).with("42").and_return(record)

      expect(build_service(id: "42").call.ar_object).to eq(record)
    end

    it "uses the current user and model when resolving the policy scope" do
      expect(scope_class).to receive(:new).with(user, Catalyst::FileExport).and_return(policy_scope)
      allow(scoped_model).to receive(:find).with("42").and_return(record)

      build_service(id: "42").call
    end

    it "raises when the requested record cannot be found" do
      allow(scoped_model).to receive(:find).with("missing").and_raise(ActiveRecord::RecordNotFound)

      expect { build_service(id: "missing").call }.to raise_error(ActiveRecord::RecordNotFound)
    end

    def build_service(id:)
      controller = Object.new
      controller.instance_variable_set(:@model, double(name: "Catalyst::FileExport", override_policy: true))
      service = described_class.new(action: double(name: "history"), ar_model: nil, params: {id:}, controller:)
      allow(service).to receive(:prepare_resource) { |ar_object| controller.instance_variable_set(:@ar_object, ar_object) }
      service
    end
  end
end
