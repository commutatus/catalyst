require "rails_helper"

RSpec.describe CmAdmin::Mcp::Tools::Models::CreateTool do
  let(:cm_model) { CmAdmin::Model.find_by(name: "DemoForm") }
  let(:tool) { CmAdmin::Mcp::Tools::Base.build_for(cm_model).find { |t| t.tool_name == "demo_form_create" } }
  let(:role) { CmRole.find_or_create_by(name: "MCP Create Role") }
  let(:user) { FactoryBot.create(:user, cm_role: role) }
  let(:permitted_actions) { %w[index show new create] }

  before do
    Current.reset
    CmCurrent.reset
    CmPermission.where(cm_role_id: role.id).destroy_all
    permitted_actions.each do |action|
      CmPermission.find_or_create_by(cm_role_id: role.id, ar_model_name: "DemoForm", action_name: action) do |permission|
        permission.scope_name = "all"
      end
    end
    %w[index show].each do |action|
      CmPermission.find_or_create_by(cm_role_id: role.id, ar_model_name: "User", action_name: action) do |permission|
        permission.scope_name = "all"
      end
    end
    Current.user = user
    CmCurrent.user_permissions = role.cm_permissions
  end

  after do
    Current.reset
    CmCurrent.reset
  end

  def call_tool(args)
    response = tool.call(**args.symbolize_keys)
    [response, JSON.parse(response.content.first[:text])]
  end

  describe "tool registration" do
    it "is only built for models that opt into create" do
      expect(tool).to be_present
      user_tools = CmAdmin::Mcp::Tools::Base.build_for(CmAdmin::Model.find_by(name: "User")).map(&:tool_name)
      expect(user_tools).not_to include("user_create")
    end

    it "keeps mcp_actions read-only by default" do
      expect(CmAdmin::Model.find_by(name: "User").available_mcp_actions).to eq(CmAdmin::Model::MCP_DEFAULT_ACTIONS)
    end

    it "is not marked read-only" do
      expect(tool.annotations_value.read_only_hint).to be(false)
    end
  end

  describe "input schema" do
    let(:schema) { tool.input_schema_value.to_h.deep_stringify_keys }
    let(:properties) { schema["properties"] }

    it "uses the cm_new form fields and marks required ones" do
      expect(properties.keys).to include("name", "age", "currency_id", "tag_ids", "status")
      expect(schema["required"]).to include("name", "age")
    end

    it "skips file upload fields" do
      expect(properties.keys).not_to include("image", "documents")
    end

    it "points select fields at their helper method" do
      expect(properties["currency_id"]).to include("x-helper-method" => "select_options_for_currency", "x-model-name" => "DemoForm")
      expect(properties["tag_ids"]["type"]).to eq(%w[array null])
    end
  end

  describe "#call" do
    it "creates the record and applies form default values" do
      response, data = nil
      expect {
        response, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id)
      }.to change(DemoForm, :count).by(1)

      expect(response.error?).to be(false)
      record = DemoForm.find(data["id"])
      expect(record).to have_attributes(name: "MCP Form", age: 30, status: "draft", is_active: false)
    end

    it "includes the admin URL of the created record when be_url is configured" do
      allow(Rails.application).to receive(:credentials).and_return({be_url: "https://be.example.com"})
      _, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id)

      expect(data["record_url"]).to eq("https://be.example.com/cm_admin/demo_forms/#{data["id"]}")
    end

    it "ignores attributes that are not form fields" do
      _, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id, "renewal_date" => "2030-01-01")

      expect(DemoForm.find(data["id"]).renewal_date).to be_nil
    end

    it "creates nested records through the nested form field" do
      constant = FactoryBot.create(:constant, :tag)
      _, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id,
        "constant_maps_attributes" => [{"constant_id" => constant.id}])

      expect(DemoForm.find(data["id"]).constant_maps.pluck(:constant_id)).to eq([constant.id])
    end

    it "returns validation errors" do
      response, data = call_tool("age" => 30, "user_id" => user.id)

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Validation failed")
      expect(data["message"]).to include("Name can't be blank")
    end

    it "accepts select values within the helper method options" do
      tag = FactoryBot.create(:constant, :tag)
      _, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id, "tag_ids" => [tag.id])

      expect(DemoForm.find(data["id"]).tag_ids).to eq([tag.id])
    end

    it "rejects select values outside the helper method options" do
      currency = FactoryBot.create(:constant, :currency)
      response, data = nil

      expect {
        response, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id, "tag_ids" => [currency.id])
      }.not_to change(DemoForm, :count)

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Validation failed")
      expect(data["message"]).to include("Tag ids has invalid option value(s): #{currency.id}")
    end

    it "rejects select values outside a nested field's helper method options" do
      currency = FactoryBot.create(:constant, :currency)
      response, data = nil

      expect {
        response, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id,
          "constant_maps_attributes" => [{"constant_id" => currency.id}])
      }.not_to change(DemoForm, :count)

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Validation failed")
    end

    it "rejects a foreign key to a record the caller cannot show" do
      CmPermission.where(cm_role_id: role.id, ar_model_name: "User", action_name: "show").destroy_all

      response, data = nil
      expect {
        response, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id)
      }.not_to change(DemoForm, :count)

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Forbidden")
    end

    it "binds the foreign key to the parent it authorized, not the raw value" do
      other = FactoryBot.create(:user)
      allow(CmAdmin::Authorization).to receive(:find_record).and_call_original
      allow(CmAdmin::Authorization).to receive(:find_record).with(anything, "#{user.id}-slug").and_return(other)

      _, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => "#{user.id}-slug")

      expect(DemoForm.find(data["id"]).user_id).to eq(other.id)
    end

    it "rejects a foreign key to a record that does not exist" do
      response, data = nil
      expect {
        response, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => 999_999)
      }.not_to change(DemoForm, :count)

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Record not found")
    end

    it "does not check audit foreign keys the form never assigns" do
      tool_class = Class.new(described_class).tap do |klass|
        klass.model = CmRole
        klass.form_input = CmAdmin::Mcp::FormInput.for_new_action(CmAdmin::Model.find_by(name: "CmRole"))
      end

      expect { tool_class.send(:ensure_foreign_keys_visible!, {"created_by_id" => 999_999}) }.not_to raise_error
    end

    context "when the role cannot create" do
      let(:permitted_actions) { %w[index show] }

      it "returns forbidden without creating" do
        response, data = nil
        expect {
          response, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id)
        }.not_to change(DemoForm, :count)

        expect(response.error?).to be(true)
        expect(data["error"]).to eq("Forbidden")
      end
    end
  end
end
