require "rails_helper"

RSpec.describe "MCP global tools" do
  def call_global_tool(tool_class, **args)
    JSON.parse(tool_class.call(**args).content.first[:text])
  end

  describe Catalyst::Mcp::Tools::Global::ListModelsTool do
    it "lists every MCP-enabled model with its slug and actions" do
      models = call_global_tool(described_class)["models"]

      expect(models.pluck("name")).to match_array(Catalyst::Mcp::Registry.mcp_models.map(&:name))
      expect(models).to include(a_hash_including("name" => "DemoForm", "slug" => "demo_form",
        "actions" => %w[list get aggregate create update approve activate assign_user export_all filtered_count quick_edit bulk_approve bulk_status_update bulk_delete]))
    end
  end

  describe Catalyst::Mcp::Tools::Global::FetchOptionsTool do
    before { allow(::Current).to receive(:user).and_return(FactoryBot.build(:user, ct_role: FactoryBot.build(:ct_role))) }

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

    context "when the user has no ct_role" do
      before { allow(::Current).to receive(:user).and_return(FactoryBot.build(:user, ct_role: nil)) }

      it "returns no options, like policy_scope fails closed" do
        expect(call_global_tool(described_class, helper_method: "select_options_for_demo_form_status")["options"]).to eq([])
      end
    end

    context "with a helper returning a flat list" do
      before do
        Catalyst::CustomHelper.define_method(:select_options_for_flat_list) { %w[draft published] }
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
      end

      after { Catalyst::CustomHelper.remove_method(:select_options_for_zero_arity) }

      it "returns its options when no context is given" do
        result = call_global_tool(described_class, helper_method: "select_options_for_zero_arity")

        expect(result["options"]).to eq([{"label" => "Only", "value" => "only"}])
      end
    end
  end

  describe Catalyst::Mcp::Tools::Global::SendEmailTool do
    let(:user) { FactoryBot.create(:user) }

    before do
      ::Current.reset
      ::Catalyst::Current.reset
      allow(::Current).to receive(:user).and_return(user)
    end

    after do
      ::Current.reset
      ::Catalyst::Current.reset
    end

    it "sends an email to the current user's own address" do
      allow(Catalyst).to receive(:send_email)

      result = call_global_tool(described_class, subject: "Hello", body: "Body")

      expect(Catalyst).to have_received(:send_email).with(hash_including(to: user.email, subject: "Hello", body: "Body"))
      expect(result["message"]).to eq("Email sent to #{user.email}")
    end

    it "forwards cc and bcc of app users, and button fields" do
      allow(Catalyst).to receive(:send_email)
      FactoryBot.create(:user, email: "cc@example.com")
      FactoryBot.create(:user, email: "b@example.com")

      call_global_tool(described_class, subject: "Hi", cc: "CC@example.com", bcc: ["b@example.com"],
        button_text: "Open", button_link: "https://example.com")

      expect(Catalyst).to have_received(:send_email).with(hash_including(cc: ["cc@example.com"], bcc: ["b@example.com"],
        button_text: "Open", button_link: "https://example.com"))
    end

    it "refuses cc or bcc addresses that aren't app users" do
      allow(Catalyst).to receive(:send_email)

      response = described_class.call(subject: "Hi", cc: "stranger@gmail.com")

      expect(response.content.first[:text]).to include("stranger@gmail.com")
      expect(Catalyst).not_to have_received(:send_email)
    end

    it "returns an error when there is no authenticated user" do
      allow(::Current).to receive(:user).and_return(nil)

      response = described_class.call(subject: "Hi")

      expect(JSON.parse(response.content.first[:text])["error"]).to eq("ArgumentError")
    end

    it "returns an error when the user has no email address" do
      allow(user).to receive(:email).and_return(nil)

      response = described_class.call(subject: "Hi")

      expect(JSON.parse(response.content.first[:text])["error"]).to eq("ArgumentError")
    end

    it "is a write tool so the bot asks for confirmation before sending" do
      expect(described_class.annotations_value.read_only_hint).to be(false)
    end
  end
end
