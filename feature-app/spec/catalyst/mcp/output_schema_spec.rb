require "rails_helper"
require "json_schemer"

RSpec.describe "MCP output schemas" do
  include McpHelpers

  before do
    ActiveStorage::Current.url_options = {host: "www.example.com", protocol: "https"}
  end

  after { ActiveStorage::Current.reset }

  def schema_errors(schema, data)
    JSONSchemer.schema(json(schema)).validate(json(data)).map { |error| "#{error["data_pointer"]} #{error["error"]}" }
  end

  def undeclared_keys(schema, data)
    json(data).keys - json(schema)["properties"].keys
  end

  def output_schema(ct_model, action)
    json(mcp_tool(ct_model.mcp_name, action).output_schema.to_h)
  end

  def populated_traits(model)
    {"DemoForm" => %i[published with_currency with_image with_documents]}.fetch(model.name, [])
  end

  def sparse_record(ct_model, model)
    record = FactoryBot.create(ct_model.singular_route_key.to_sym)
    nullable = model.columns.select { |column| column.null && !%w[id created_at updated_at].include?(column.name) }
    record.update_columns(nullable.to_h { |column| [column.name, nil] })
    record.reload
  end

  Catalyst::Mcp::Registry.mcp_models.each do |ct_model|
    describe ct_model.name do
      let(:model) { ct_model.name.constantize }
      let(:records) { [FactoryBot.create(ct_model.singular_route_key.to_sym, *populated_traits(model)), sparse_record(ct_model, model)] }

      it "matches the list output schema for populated and nil-heavy records" do
        schema = output_schema(ct_model, "list")
        rows = records.map { |record| Catalyst::Mcp::RecordSerializer.fields(record, ct_model, :index) }
        response = {data: rows, pagination: {current_page: 1, per_page: 20, total_count: rows.size, total_pages: 1, has_more: false}}

        expect(schema_errors(schema, response)).to be_empty
        expect(rows.flat_map { |row| undeclared_keys(schema["properties"]["data"]["items"], row) }).to be_empty
      end

      it "matches the get output schema for populated and nil-heavy records" do
        schema = output_schema(ct_model, "get")

        records.each do |record|
          response = Catalyst::Mcp::RecordSerializer.show(record, ct_model)

          expect(schema_errors(schema, response)).to be_empty
          expect(undeclared_keys(schema, response)).to be_empty
        end
      end
    end
  end

  describe "aggregate tool" do
    include_context "with open MCP access"

    let(:schema) { json(mcp_tool("demo_form", "aggregate").output_schema.to_h) }

    before do
      FactoryBot.create(:demo_form, age: 20, price: 10.5)
      FactoryBot.create(:demo_form, :published, age: 40, price: 0.75)
    end

    it "matches the output schema for simple, grouped and empty results" do
      [{function: "count"}, {function: "sum", column: "price"}, {function: "avg", column: "age"},
        {function: "count", group_by: "status"}, {function: "sum", column: "price", group_by: "status"},
        {function: "max", column: "age", filters: {status: ["archived"]}}].each do |args|
        expect(schema_errors(schema, call_mcp_tool("demo_form", "aggregate", **args))).to be_empty, args.inspect
      end
    end
  end

  describe "global tools" do
    def global_output(tool_class, **args)
      [json(tool_class.output_schema.to_h), JSON.parse(tool_class.call(**args).content.first[:text])]
    end

    it "matches the list_models output schema" do
      role = Catalyst::Testing::Roles.build(DemoForm => %i[index])
      allow(::Current).to receive(:user).and_return(FactoryBot.create(:user, ct_role: role))
      schema, response = global_output(Catalyst::Mcp::Tools::Global::ListModelsTool)

      expect(response["models"]).not_to be_empty
      expect(schema_errors(schema, response)).to be_empty
    end

    it "matches the fetch_options output schema" do
      role = Catalyst::Testing::Roles.build(DemoForm => %i[index])
      allow(::Current).to receive(:user).and_return(FactoryBot.create(:user, ct_role: role))
      schema, response = global_output(Catalyst::Mcp::Tools::Global::FetchOptionsTool, helper_method: "select_options_for_demo_form_status")

      expect(response["options"]).not_to be_empty
      expect(schema_errors(schema, response)).to be_empty
    end
  end

  describe "DemoForm populated record" do
    let(:ct_model) { Catalyst::Mcp::Registry.find_model!("demo_form") }
    let(:record) { FactoryBot.create(:demo_form, *populated_traits(DemoForm)) }

    it "serializes attachments as URLs" do
      show = json(Catalyst::Mcp::RecordSerializer.show(record, ct_model))

      expect(show).to include("image" => start_with("https://www.example.com"), "documents" => be_a(String))
    end
  end
end
