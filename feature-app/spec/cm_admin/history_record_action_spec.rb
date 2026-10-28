require "rails_helper"

RSpec.describe CmAdmin::Actions::Record do
  describe "#call" do
    let(:user) { double("user") }
    let(:record) { double("record") }
    let(:scoped_model) { double("policy-scoped model") }
    let(:policy_scope) { double("policy scope", resolve: scoped_model) }
    let(:scope_class) { double("show policy scope class") }

    before do
      allow(Current).to receive(:user).and_return(user)
      allow(scope_class).to receive(:new).with(user, CtFileExport).and_return(policy_scope)
      stub_const("CmAdmin::CtFileExportPolicyShowScope", scope_class)
      allow(CtFileExport).to receive(:find).and_return(record)
    end

    it "fetches the requested record for the history action through the show policy scope" do
      expect(scoped_model).to receive(:find).with("42").and_return(record)

      result = build_service("history", id: "42").call

      expect(result.ar_object).to eq(record)
    end

    it "uses the current user and model when resolving the policy scope" do
      expect(scope_class).to receive(:new).with(user, CtFileExport).and_return(policy_scope)
      allow(scoped_model).to receive(:find).with("42").and_return(record)

      build_service("history", id: "42").call
    end

    it "continues to fetch records for the show action" do
      expect(scoped_model).to receive(:find).with("42").and_return(record)

      expect(build_service("show", id: "42").call.ar_object).to eq(record)
    end

    it "keeps using the preloaded record for actions other than show and history" do
      assigned_record = double("preloaded record")

      expect(build_service("edit", id: "42", assigned_record:).call.ar_object).to eq(assigned_record)
    end

    it "raises when the requested history record cannot be found" do
      allow(scoped_model).to receive(:find).with("missing").and_raise(ActiveRecord::RecordNotFound)

      expect { build_service("history", id: "missing").call }
        .to raise_error(ActiveRecord::RecordNotFound)
    end

    def build_service(action_name, id:, assigned_record: nil)
      action = double(name: action_name)
      model = double(name: "CtFileExport")
      controller = Object.new
      controller.instance_variable_set(:@model, model)
      controller.instance_variable_set(:@ar_object, assigned_record)
      service = described_class.new(action:, ar_model: nil, params: {id:}, controller:)
      allow(service).to receive(:prepare_resource) { |ar_object| ar_object }
      service
    end
  end
end
