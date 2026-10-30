require "rails_helper"
require "json_schemer"

# Validates what the list and get tools return against the output schemas they declare, so a declared type
# cannot drift from the value the serializers produce for populated or nil-heavy records.
RSpec.describe "MCP output schemas" do
  before do
    ActiveStorage::Current.url_options = {host: "www.example.com", protocol: "https"}
  end

  after { ActiveStorage::Current.reset }

  def json(value)
    JSON.parse(value.to_json)
  end

  def schema_errors(schema, data)
    JSONSchemer.schema(json(schema)).validate(json(data)).map { |error| "#{error["data_pointer"]} #{error["error"]}" }
  end

  def undeclared_keys(schema, data)
    json(data).keys - json(schema)["properties"].keys
  end

  def populated_traits(model)
    {"DemoForm" => %i[published with_currency with_image with_documents]}.fetch(model.name, [])
  end

  # Sets every nullable column to nil, so the null branch of each declared type is exercised
  def sparse_record(model)
    record = FactoryBot.create(model.model_name.element)
    nullable = model.columns.select { |column| column.null && !%w[id created_at updated_at].include?(column.name) }
    record.update_columns(nullable.to_h { |column| [column.name, nil] })
    record.reload
  end

  CmAdmin::Mcp::ModelResolver.mcp_models.each do |cm_model|
    describe cm_model.name do
      let(:model) { cm_model.name.constantize }
      let(:records) { [FactoryBot.create(model.model_name.element, *populated_traits(model)), sparse_record(model)] }

      it "matches the list output schema for populated and nil-heavy records" do
        response = CmAdmin::Mcp::ToolFactory.paginate(model.where(id: records.map(&:id)).order(:id), {}, cm_model:)
        schema = CmAdmin::Mcp::Tools::Models::ListTool.build_output_schema(cm_model)

        expect(schema_errors(schema, response)).to be_empty
        expect(response[:data].flat_map { |row| undeclared_keys(schema[:properties][:data][:items], row) }).to be_empty
      end

      it "matches the get output schema for populated and nil-heavy records" do
        schema = CmAdmin::Mcp::Tools::Models::GetTool.build_output_schema(cm_model)

        records.each do |record|
          response = CmAdmin::Mcp::Serializers::Show.serialize(cm_model, record)

          expect(schema_errors(schema, response)).to be_empty
          expect(undeclared_keys(schema, response)).to be_empty
        end
      end
    end
  end

  describe "DemoForm populated record" do
    let(:cm_model) { CmAdmin::Mcp::ModelResolver.find_model!("demo_form") }
    let(:record) { FactoryBot.create(:demo_form, *populated_traits(DemoForm)) }

    it "returns real values for the covered field types instead of nil from a rescued error" do
      show = json(CmAdmin::Mcp::Serializers::Show.serialize(cm_model, record))

      expect(show).to include("status" => "published", "price" => be_a(Float), "currency_short_code" => "INR",
        "budget" => {"cents" => record.budget.cents, "currency_iso" => record.budget.currency.iso_code},
        "image" => start_with("https://www.example.com"), "documents" => be_a(String))
    end
  end

  describe "declared types" do
    let(:schema_for) { ->(field) { CmAdmin::Mcp::Serializers::FieldSchema.field_schema(field, DemoForm) } }

    it "makes array columns nullable" do
      expect(CmAdmin::Mcp::Serializers::FieldSchema.map_column_type_to_json_schema(:bigint, array: true))
        .to eq(type: %w[array null], items: {type: %w[integer null]})
    end

    it "declares money fields without a column as the Money object" do
      expect(schema_for.call(CmAdmin::Models::Field.new(:total, field_type: :money)))
        .to eq(type: %w[object null], properties: {cents: {type: "integer"}, currency_iso: {type: "string"}})
    end

    it "declares date fields without a column as plain strings, since their values may be timestamps" do
      expect(schema_for.call(CmAdmin::Models::Field.new(:submitted_at, field_type: :date))).to eq(type: %w[string null])
    end
  end
end
