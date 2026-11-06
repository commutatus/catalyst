require "rails_helper"

RSpec.describe CmAdmin::Mcp::ToolSchema do
  include McpHelpers

  let(:cm_model) { CmAdmin::Mcp::Registry.find_model!("demo_form") }

  describe ".show_properties" do
    let(:properties) { json(described_class.show_properties(cm_model)) }

    it "declares integer columns as nullable integers" do
      expect(properties["age"]).to eq("type" => %w[integer null])
    end

    it "declares decimal columns as nullable numbers" do
      expect(properties["price"]).to eq("type" => %w[number null])
    end

    it "declares date columns as nullable dates" do
      expect(properties["birth_date"]).to eq("type" => %w[string null], "format" => "date")
    end

    it "declares enum columns with their names and null" do
      expect(properties["status"]).to eq("type" => %w[string null], "enum" => ["draft", "published", "rejected", "archived", nil])
    end

    it "declares money fields as a nullable object of cents and currency" do
      expect(properties["budget"]).to eq(
        "type" => %w[object null],
        "properties" => {"cents" => {"type" => "integer"}, "currency_iso" => {"type" => "string"}}
      )
    end

    it "declares an associated field by the column of the associated model" do
      expect(properties["currency_short_code"]).to eq("type" => %w[string null])
    end

    it "always declares id" do
      expect(properties["id"]).to eq("type" => %w[integer null])
    end

    it "declares friendly_id as a nullable string" do
      expect(properties["friendly_id"]).to include("type" => %w[string null])
    end
  end

  describe ".show_properties for fields without a column" do
    def properties_for(*fields)
      allow(described_class).to receive(:action_fields).and_return(fields)
      json(described_class.show_properties(cm_model))
    end

    it "declares a date field as a nullable string, since its value may be a timestamp" do
      field = CmAdmin::Models::Field.new(:submitted_at, field_type: :date)

      expect(properties_for(field)["submitted_at"]).to eq("type" => %w[string null])
    end

    it "declares a money field as a nullable money object" do
      field = CmAdmin::Models::Field.new(:total, field_type: :money)

      expect(properties_for(field)["total"]).to include("type" => %w[object null])
    end
  end

  describe ".show_properties for a model without declared fields" do
    let(:properties) do
      allow(described_class).to receive(:action_fields).and_return([])
      json(described_class.show_properties(cm_model))
    end

    it "declares every column" do
      expect(properties.keys).to include(*(DemoForm.column_names - ["api_token"]))
    end

    it "leaves out credential columns" do
      expect(properties).not_to have_key("api_token")
    end

    it "declares rich text as a nullable string" do
      expect(properties["content"]).to include("type" => %w[string null])
    end

    it "declares array columns as nullable arrays" do
      expect(properties["tag_ids"]).to eq("type" => %w[array null], "items" => {"type" => %w[integer null]})
    end
  end

  describe ".index_properties" do
    it "declares only the index columns" do
      keys = json(described_class.index_properties(cm_model)).keys

      expect(keys).to include("id", "name", "status")
      expect(keys).not_to include("price", "budget")
    end
  end

  describe ".field_key" do
    let(:fields) { described_class.action_fields(cm_model, :show) }

    it "is the field name for a plain field" do
      expect(described_class.field_key(fields.find { |field| field.field_name == :age })).to eq("age")
    end

    it "is the association and field name for an association field" do
      expect(described_class.field_key(fields.find { |field| field.field_name == :short_code })).to eq("currency_short_code")
    end
  end

  describe ".filter_schema" do
    let(:properties) { json(described_class.filter_schema(cm_model)[:properties]) }

    it "leaves out the search filter" do
      expect(properties).not_to have_key("name")
    end

    it "declares a multi select filter as an array of strings" do
      expect(properties["status"]).to include(
        "type" => "array", "items" => {"type" => "string"}, "x-filter-type" => "multi_select",
        "x-helper-method" => "select_options_for_demo_form_status", "x-model-name" => "DemoForm"
      )
    end

    it "declares a single select filter as a string" do
      expect(properties["user_id"]).to include("type" => "string", "x-filter-type" => "single_select")
    end

    it "declares a text filter as a string without a helper" do
      expect(properties["email"]).to include("type" => "string", "x-filter-type" => "string")
      expect(properties["email"]).not_to have_key("x-helper-method")
    end
  end
end
