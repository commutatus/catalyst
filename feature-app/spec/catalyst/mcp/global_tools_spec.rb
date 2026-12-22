require "rails_helper"

RSpec.describe "MCP global tools" do
  include Catalyst::Testing::Helpers

  def call_global_tool(tool_class, **args)
    JSON.parse(tool_class.call(**args).content.first[:text])
  end

  describe Catalyst::Mcp::Tools::Global::ListModelsTool do
    def sign_in_with(permissions)
      allow(::Current).to receive(:user).and_return(FactoryBot.create(:user, ct_role: catalyst_role(permissions)))
    end

    it "lists only the models and actions the role has a permission on" do
      sign_in_with(DemoForm => %i[index])
      models = call_global_tool(described_class)["models"]

      expect(models.map { |model| model.slice("name", "actions") }).to eq([{"name" => "DemoForm", "actions" => %w[list aggregate]}])
    end

    it "lists nothing for a user without a role" do
      allow(::Current).to receive(:user).and_return(FactoryBot.build(:user, ct_role: nil))

      expect(call_global_tool(described_class)["models"]).to eq([])
    end

    it "lists every MCP-enabled model with its slug and actions for a role with every permission" do
      sign_in_with(Catalyst::Mcp::Registry.mcp_models.to_h { |model| [model.ar_model, :all] })
      models = call_global_tool(described_class)["models"]

      expect(models.pluck("name")).to match_array(Catalyst::Mcp::Registry.mcp_models.map(&:name))
      expect(models).to include(a_hash_including("name" => "DemoForm", "slug" => "demo_form",
        "actions" => %w[list get aggregate create update approve activate assign_user export_all filtered_count quick_edit bulk_approve bulk_status_update bulk_delete]))
    end
  end

  describe Catalyst::Mcp::Tools::Global::FetchOptionsTool do
    # DemoForm and LeaveRequest declare the helpers used below on their filters and fields.
    let(:role) { catalyst_role(DemoForm => %i[index], LeaveRequest => %i[index]) }

    before { allow(::Current).to receive(:user).and_return(FactoryBot.create(:user, ct_role: role)) }

    def declare_helper(name, model_name = "DemoForm")
      allow(Catalyst::HelperMethodAllowlist).to receive(:declared_helpers)
        .and_wrap_original { |original| original.call.merge(name => Set[model_name]) }
    end

    it "returns label and value pairs for a select helper" do
      result = call_global_tool(described_class, helper_method: "select_options_for_demo_form_status")

      expect(result["helper_method"]).to eq("select_options_for_demo_form_status")
      expect(result["options"]).to include({"label" => "Draft", "value" => "draft"}, {"label" => "Published", "value" => "published"})
    end

    it "returns every value as a string, so it can be passed straight back into a filter" do
      user = FactoryBot.create(:user)
      result = call_global_tool(described_class, helper_method: "select_options_for_user")

      expect(result["options"]).to include({"label" => user.full_name, "value" => user.id.to_s})
    end

    it "returns no options for an unknown helper" do
      expect(call_global_tool(described_class, helper_method: "no_such_helper")["options"]).to eq([])
    end

    it "never calls class methods on a model or any other constant" do
      expect(DemoForm).not_to receive(:delete_all)
      expect(Kernel).not_to receive(:exit)

      [{helper_method: "delete_all", model_name: "DemoForm"}, {helper_method: "delete_all"},
        {helper_method: "exit", model_name: "Kernel"}].each do |args|
        expect(call_global_tool(described_class, **args)["options"]).to eq([])
      end
    end

    context "when the role has no permission on a model that declares the helper" do
      let(:role) { catalyst_role(Job => %i[index]) }

      it "returns no options" do
        expect(call_global_tool(described_class, helper_method: "select_options_for_demo_form_status")["options"]).to eq([])
      end
    end

    context "when the user has no ct_role" do
      before { allow(::Current).to receive(:user).and_return(FactoryBot.build(:user, ct_role: nil)) }

      it "returns no options, like policy_scope fails closed" do
        expect(call_global_tool(described_class, helper_method: "select_options_for_demo_form_status")["options"]).to eq([])
      end
    end

    context "with a helper returning a flat list" do
      before do
        Catalyst::CustomHelper.define_method(:select_options_for_flat_list) { %w[draft published] }
        declare_helper(:select_options_for_flat_list)
      end

      after { Catalyst::CustomHelper.remove_method(:select_options_for_flat_list) }

      it "uses each entry as both label and value" do
        result = call_global_tool(described_class, helper_method: "select_options_for_flat_list")

        expect(result["options"]).to eq([{"label" => "draft", "value" => "draft"}, {"label" => "published", "value" => "published"}])
      end
    end

    context "with a helper that takes no arguments" do
      before do
        Catalyst::CustomHelper.define_method(:select_options_for_zero_arity) { [["Only", "only"]] }
        declare_helper(:select_options_for_zero_arity)
      end

      after { Catalyst::CustomHelper.remove_method(:select_options_for_zero_arity) }

      it "returns its options when no context is given" do
        result = call_global_tool(described_class, helper_method: "select_options_for_zero_arity")

        expect(result["options"]).to eq([{"label" => "Only", "value" => "only"}])
      end
    end
  end
end
