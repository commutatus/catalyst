require "rails_helper"

RSpec.describe CmAdmin::Mcp::Authorization do
  describe ".authorize!" do
    let(:record) { FactoryBot.create(:demo_form) }

    it "raises when the policy denies access" do
      stub_const("CmAdmin::DemoFormPolicy", Class.new {
        def initialize(*)
        end

        def show?
          false
        end
      })

      expect { described_class.authorize!(DemoForm, record, :show) }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "raises when the model has no policy" do
      hide_const("CmAdmin::DemoFormPolicy")

      expect { described_class.authorize!(DemoForm, record, :show) }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "does not allow access when the policy raises an error" do
      stub_const("CmAdmin::DemoFormPolicy", Class.new {
        def initialize(*)
        end

        def show?
          nil.upcase
        end
      })

      expect { described_class.authorize!(DemoForm, record, :show) }.to raise_error(NoMethodError)
    end
  end

  describe "list and aggregate permissions" do
    include McpHelpers

    let(:role) { FactoryBot.create(:cm_role) }

    before do
      FactoryBot.create(:demo_form)
      allow(::Current).to receive(:user).and_return(FactoryBot.create(:user, cm_role: role))
    end

    it "forbids a role without the index permission" do
      expect(call_mcp_tool("demo_form", "list")["error"]).to eq("Forbidden")
      expect(call_mcp_tool("demo_form", "aggregate", function: "count")["error"]).to eq("Forbidden")
    end

    it "allows a role with the index permission" do
      CmPermission.create!(cm_role: role, ar_model_name: "DemoForm", action_name: "index", scope_name: "all")

      expect(call_mcp_tool("demo_form", "list")["pagination"]["total_count"]).to be_positive
      expect(call_mcp_tool("demo_form", "aggregate", function: "count")["result"]).to be_positive
    end
  end

  describe ".policy_scope" do
    before do
      FactoryBot.create(:demo_form)
      allow(::Current).to receive(:user).and_return(FactoryBot.build(:user))
    end

    it "returns no records when the model has no policy scope" do
      hide_const("CmAdmin::DemoFormPolicyIndexScope")

      expect(described_class.policy_scope(DemoForm)).to be_empty
    end

    it "returns no records when the user has no role" do
      allow(::Current).to receive(:user).and_return(FactoryBot.build(:user, cm_role: nil))

      expect(described_class.policy_scope(DemoForm)).to be_empty
    end

    it "returns no records when the user class has no cm_role" do
      allow(::Current).to receive(:user).and_return(Object.new)

      expect(described_class.policy_scope(DemoForm)).to be_empty
    end

    it "raises when the policy scope itself fails" do
      stub_const("CmAdmin::DemoFormPolicyIndexScope", Class.new {
        def initialize(*)
        end

        def resolve
          nil.upcase
        end
      })

      expect { described_class.policy_scope(DemoForm) }.to raise_error(NoMethodError)
    end
  end
end
