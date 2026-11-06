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

  def output_schema(cm_model, action)
    json(mcp_tool(cm_model.name.underscore, action).output_schema.to_h)
  end

  def populated_traits(model)
    {"DemoForm" => %i[published with_currency with_image with_documents]}.fetch(model.name, [])
  end

  def sparse_record(model)
    record = FactoryBot.create(model.model_name.element)
    nullable = model.columns.select { |column| column.null && !%w[id created_at updated_at].include?(column.name) }
    record.update_columns(nullable.to_h { |column| [column.name, nil] })
    record.reload
  end

  CmAdmin::Mcp::Registry.mcp_models.each do |cm_model|
    describe cm_model.name do
      let(:model) { cm_model.name.constantize }
      let(:records) { [FactoryBot.create(model.model_name.element, *populated_traits(model)), sparse_record(model)] }

      it "matches the list output schema for populated and nil-heavy records" do
        schema = output_schema(cm_model, "list")
        rows = records.map { |record| CmAdmin::Mcp::RecordSerializer.fields(record, cm_model, :index) }
        response = {data: rows, pagination: {current_page: 1, per_page: 20, total_count: rows.size, total_pages: 1, has_more: false}}

        expect(schema_errors(schema, response)).to be_empty
        expect(rows.flat_map { |row| undeclared_keys(schema["properties"]["data"]["items"], row) }).to be_empty
      end

      it "matches the get output schema for populated and nil-heavy records" do
        schema = output_schema(cm_model, "get")

        records.each do |record|
          response = CmAdmin::Mcp::RecordSerializer.show(record, cm_model)

          expect(schema_errors(schema, response)).to be_empty
          expect(undeclared_keys(schema, response)).to be_empty
        end
      end
    end
  end

  describe "DemoForm populated record" do
    let(:cm_model) { CmAdmin::Mcp::Registry.find_model!("demo_form") }
    let(:record) { FactoryBot.create(:demo_form, *populated_traits(DemoForm)) }

    it "returns real values for the covered field types instead of nil from a rescued error" do
      show = json(CmAdmin::Mcp::RecordSerializer.show(record, cm_model))

      expect(show).to include("status" => "published", "price" => be_a(Float), "currency_short_code" => "INR",
        "budget" => {"cents" => record.budget.cents, "currency_iso" => record.budget.currency.iso_code},
        "image" => start_with("https://www.example.com"), "documents" => be_a(String))
    end
  end
end
