require "rails_helper"

RSpec.describe Catalyst::Mcp::Tools::Models::UpdateTool do
  let(:ct_model) { Catalyst::Model.find_by(name: "DemoForm") }
  let(:tool) { Catalyst::Mcp::Tools::Base.build_for(ct_model).find { |t| t.tool_name == "demo_form_update" } }
  let(:role) do
    Catalyst::Role.find_or_create_by(name: "MCP Update Role").tap do |r|
      r.update!(is_catalyst_ai_enabled: true)
    end
  end
  let(:user) { FactoryBot.create(:user, ct_role: role) }
  let(:permitted_actions) { %w[index show edit update] }
  let!(:record) { FactoryBot.create(:demo_form, :published, name: "Old Name", is_active: false, user:) }

  before do
    Current.reset
    Catalyst::Current.reset
    Catalyst::Permission.where(ct_role_id: role.id).destroy_all
    permitted_actions.each do |action|
      Catalyst::Permission.find_or_create_by(ct_role_id: role.id, ar_model_name: "DemoForm", action_name: action) do |permission|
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
    it "is only built for models that opt into update" do
      expect(tool).to be_present
      user_tools = Catalyst::Mcp::Tools::Base.build_for(Catalyst::Model.find_by(name: "User")).map(&:tool_name)
      expect(user_tools).not_to include("user_update")
    end

    it "is not marked read-only" do
      expect(tool.annotations_value.read_only_hint).to be(false)
    end
  end

  describe "input schema" do
    let(:schema) { tool.input_schema_value.to_h.deep_stringify_keys }
    let(:properties) { schema["properties"] }

    it "requires only id and uses the ct_edit form fields" do
      expect(schema["required"]).to eq(["id"])
      expect(properties.keys).to include("id", "name", "age", "currency_id", "tag_ids", "status",
        "constant_maps_attributes")
    end

    it "accepts file upload fields as base64 or url objects" do
      expect(properties.keys).to include("image", "documents")
      expect(properties["image"]["type"]).to eq("object")
    end

    it "points select fields at their helper method" do
      expect(properties["currency_id"]).to include("x-helper-method" => "select_options_for_currency", "x-model-name" => "DemoForm")
      expect(properties["tag_ids"]["type"]).to eq(%w[array null])
    end
  end

  describe "#call" do
    it "updates only the submitted fields and keeps the rest" do
      response, data = call_tool("id" => record.id, "age" => 45)

      expect(response.error?).to be(false)
      expect(data["id"]).to eq(record.id)
      record.reload
      expect(record.age).to eq(45)
      expect(record.name).to eq("Old Name")
      expect(record.status).to eq("published")
      expect(record.is_active).to be(false)
    end

    it "attaches a base64 file without changing other fields" do
      response, = call_tool("id" => record.id, "image" => {"base64" => Base64.strict_encode64("png"), "filename" => "logo.png"})

      expect(response.error?).to be(false)
      record.reload
      expect(record.image.filename.to_s).to eq("logo.png")
      expect(record.name).to eq("Old Name")
    end

    it "ignores attributes that are not form fields" do
      call_tool("id" => record.id, "api_token" => "secret-token", "position" => 99)

      record.reload
      expect(record.api_token).to be_nil
      expect(record.position).to eq(0)
    end

    it "drops fields whose display_if fails on the updated record" do
      call_tool("id" => record.id, "description" => "New description")

      expect(record.reload.description).not_to eq("New description")
    end

    it "updates fields behind display_if once the record satisfies it" do
      call_tool("id" => record.id, "is_active" => true, "description" => "New description")

      expect(record.reload.description).to eq("New description")
    end

    it "updates an existing nested row matched by id" do
      tag = FactoryBot.create(:constant, :tag)
      constant_map = record.constant_maps.create!(constant: tag)
      new_tag = FactoryBot.create(:constant, :tag)

      call_tool("id" => record.id,
        "constant_maps_attributes" => [{"id" => constant_map.id, "constant_id" => new_tag.id}])

      expect(constant_map.reload.constant_id).to eq(new_tag.id)
    end

    it "creates new nested rows without an id" do
      tag = FactoryBot.create(:constant, :tag)

      expect {
        call_tool("id" => record.id, "constant_maps_attributes" => [{"constant_id" => tag.id}])
      }.to change { record.constant_maps.count }.by(1)
    end

    it "destroys nested rows flagged with _destroy" do
      constant_map = record.constant_maps.create!(constant: FactoryBot.create(:constant, :tag))

      expect {
        call_tool("id" => record.id, "constant_maps_attributes" => [{"id" => constant_map.id, "_destroy" => true}])
      }.to change { ConstantMap.exists?(constant_map.id) }.from(true).to(false)
    end

    it "returns validation errors" do
      response, data = call_tool("id" => record.id, "name" => "")

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Validation failed")
      expect(data["message"]).to include("Name can't be blank")
      expect(record.reload.name).to eq("Old Name")
    end

    it "rejects select values outside the helper method options" do
      currency = FactoryBot.create(:constant, :currency)
      response, data = call_tool("id" => record.id, "tag_ids" => [currency.id])

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Validation failed")
      expect(data["message"]).to include("Tag ids has invalid option value(s): #{currency.id}")
      expect(record.reload.tag_ids).to eq([])
    end

    it "returns not found for an unknown id" do
      response, data = call_tool("id" => record.id + 1000, "name" => "New")

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Record not found")
    end

    context "when the role cannot update" do
      let(:permitted_actions) { %w[index show] }

      it "returns forbidden without updating" do
        response, data = call_tool("id" => record.id, "name" => "New Name")

        expect(response.error?).to be(true)
        expect(data["error"]).to eq("Forbidden")
        expect(record.reload.name).to eq("Old Name")
      end

      it "returns forbidden for an unknown id too, so ids can't be probed" do
        _response, data = call_tool("id" => record.id + 1000, "name" => "New Name")

        expect(data["error"]).to eq("Forbidden")
      end
    end
  end
end
