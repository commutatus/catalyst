require "rails_helper"

RSpec.describe Catalyst::Mcp::Tools::Models::CreateTool do
  let(:ct_model) { Catalyst::Model.find_by(name: "DemoForm") }
  let(:tool) { Catalyst::Mcp::Tools::Base.build_for(ct_model).find { |t| t.tool_name == "demo_form_create" } }
  let(:role) do
    Catalyst::Role.find_or_create_by(name: "MCP Create Role").tap do |r|
      r.update!(is_catalyst_ai_enabled: true)
    end
  end
  let(:user) { FactoryBot.create(:user, ct_role: role) }
  let(:permitted_actions) { %w[index show new create] }

  before do
    Current.reset
    Catalyst::Current.reset
    Catalyst::Permission.where(ct_role_id: role.id).destroy_all
    permitted_actions.each do |action|
      Catalyst::Permission.find_or_create_by(ct_role_id: role.id, ar_model_name: "DemoForm", action_name: action) do |permission|
        permission.scope_name = "all"
      end
    end
    %w[index show].each do |action|
      Catalyst::Permission.find_or_create_by(ct_role_id: role.id, ar_model_name: "User", action_name: action) do |permission|
        permission.scope_name = "all"
      end
    end
    Current.user = user
    Catalyst::Current.user_permissions = role.ct_permissions
  end

  after do
    Current.reset
    Catalyst::Current.reset
  end

  def call_tool(args)
    response = tool.call(**args.symbolize_keys)
    [response, JSON.parse(response.content.first[:text])]
  end

  describe "tool registration" do
    it "is only built for models that opt into create" do
      expect(tool).to be_present
      user_tools = Catalyst::Mcp::Tools::Base.build_for(Catalyst::Model.find_by(name: "User")).map(&:tool_name)
      expect(user_tools).not_to include("user_create")
    end

    it "keeps mcp_actions read-only by default" do
      expect(Catalyst::Model.find_by(name: "User").available_mcp_actions).to eq(Catalyst::Model::MCP_DEFAULT_ACTIONS)
    end

    it "is not marked read-only" do
      expect(tool.annotations_value.read_only_hint).to be(false)
    end
  end

  describe "input schema" do
    let(:schema) { tool.input_schema_value.to_h.deep_stringify_keys }
    let(:properties) { schema["properties"] }

    it "uses the ct_new form fields and marks required ones" do
      expect(properties.keys).to include("name", "age", "currency_id", "tag_ids", "status")
      expect(schema["required"]).to include("name", "age")
    end

    it "accepts file upload fields as base64 or url objects" do
      expect(properties.keys).to include("image", "documents")
      expect(properties["image"]["type"]).to eq("object")
      expect(properties["documents"]).to include("type" => "array", "items" => include("type" => "object"))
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

      expect(data["record_url"]).to eq("https://be.example.com/catalyst/demo_forms/#{data["id"]}")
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

    it "attaches base64 files to single and multi file fields" do
      png = Base64.strict_encode64("png-bytes")
      _, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id,
        "image" => {"base64" => "data:image/png;base64,#{png}", "filename" => "logo.png", "content_type" => "image/png"},
        "documents" => [{"base64" => png, "filename" => "a.pdf"}, {"base64" => png, "filename" => "b.pdf"}])

      record = DemoForm.find(data["id"])
      expect(record.image.filename.to_s).to eq("logo.png")
      expect(record.image.download).to eq("png-bytes")
      expect(record.documents.map { |doc| doc.filename.to_s }).to eq(["a.pdf", "b.pdf"])
    end

    it "rejects base64 files without a filename" do
      response, data = nil
      expect {
        response, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id,
          "image" => {"base64" => Base64.strict_encode64("png")})
      }.not_to change(DemoForm, :count)

      expect(response.error?).to be(true)
      expect(data["message"]).to include("filename is required with base64")
    end

    it "rejects url files that point at private addresses" do
      response, data = nil
      expect {
        response, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id,
          "image" => {"url" => "http://127.0.0.1/logo.png"})
      }.not_to change(DemoForm, :count)

      expect(response.error?).to be(true)
      expect(data["message"]).to include("url host is not allowed")
    end

    it "downloads url files and attaches them" do
      allow(Catalyst::Mcp::Upload).to receive(:public_address).and_return("93.184.216.34")
      allow(Catalyst::Mcp::Upload).to receive(:download).and_return(["remote-bytes", "image/png"])

      _, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id,
        "image" => {"url" => "https://files.example.com/photos/logo.png"})

      expect(DemoForm.find(data["id"]).image.download).to eq("remote-bytes")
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
      Catalyst::Permission.where(ct_role_id: role.id, ar_model_name: "User", action_name: "show").destroy_all

      response, data = nil
      expect {
        response, data = call_tool("name" => "MCP Form", "age" => 30, "user_id" => user.id)
      }.not_to change(DemoForm, :count)

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Forbidden")
    end

    it "binds the foreign key to the parent it authorized, not the raw value" do
      other = FactoryBot.create(:user)
      allow(Catalyst::Authorization).to receive(:find_record).and_call_original
      allow(Catalyst::Authorization).to receive(:find_record).with(anything, "#{user.id}-slug").and_return(other)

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
        klass.model = Catalyst::Role
        klass.form_input = Catalyst::Mcp::FormInput.for_new_action(Catalyst::Model.find_by(name: "Catalyst::Role"))
      end

      expect { tool_class.send(:ensure_foreign_keys_visible!, {"created_by_id" => 999_999}) }.not_to raise_error
    end

    describe "polymorphic parents" do
      let(:tool_class) do
        Class.new(described_class).tap do |klass|
          klass.model = ConstantMap
          klass.form_input = Catalyst::Mcp::FormInput.new(ConstantMap, [])
        end
      end
      let(:demo_form) { FactoryBot.create(:demo_form) }

      it "binds the parent it authorized" do
        args = {"mappable_id" => demo_form.id.to_s, "mappable_type" => "DemoForm"}

        tool_class.send(:ensure_foreign_keys_visible!, args)

        expect(args).to eq("mappable_id" => demo_form.id, "mappable_type" => "DemoForm")
      end

      it "rejects a parent model outside the allowed list" do
        args = {"mappable_id" => user.id, "mappable_type" => "User"}

        expect { tool_class.send(:ensure_foreign_keys_visible!, args) }
          .to raise_error(ArgumentError, /mappable_type must be one of: Catalyst::Prompt, DemoForm/)
      end

      it "rejects an id without a type" do
        expect { tool_class.send(:ensure_foreign_keys_visible!, {"mappable_id" => demo_form.id}) }
          .to raise_error(ArgumentError, /must be given together/)
      end

      it "rejects a parent the caller cannot show" do
        Catalyst::Permission.where(ct_role_id: role.id, ar_model_name: "DemoForm", action_name: "show").destroy_all
        args = {"mappable_id" => demo_form.id, "mappable_type" => "DemoForm"}

        expect { tool_class.send(:ensure_foreign_keys_visible!, args) }.to raise_error(Pundit::NotAuthorizedError)
      end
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
