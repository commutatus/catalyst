require "rails_helper"

RSpec.describe Catalyst::Mcp::ToolSchema do
  include McpHelpers

  let(:ct_model) { Catalyst::Mcp::Registry.find_model!("demo_form") }

  describe ".show_properties" do
    let(:properties) { json(described_class.show_properties(ct_model)) }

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

    it "declares friendly_id as a nullable string" do
      expect(properties["friendly_id"]).to include("type" => %w[string null])
    end
  end

  describe ".show_properties for fields without a column" do
    def properties_for(*fields)
      allow(described_class).to receive(:action_fields).and_return(fields)
      json(described_class.show_properties(ct_model))
    end

    it "declares a date field as a nullable string, since its value may be a timestamp" do
      field = Catalyst::Models::Field.new(:submitted_at, field_type: :date)

      expect(properties_for(field)["submitted_at"]).to eq("type" => %w[string null])
    end

    it "does not declare a type for a computed field without one" do
      field = Catalyst::Models::Field.new(:hourly_rate)

      expect(properties_for(field)["hourly_rate"]).to eq({})
    end

    it "declares a money field as a nullable money object" do
      field = Catalyst::Models::Field.new(:total, field_type: :money)

      expect(properties_for(field)["total"]).to include("type" => %w[object null])
    end
  end

  describe ".show_properties for a model without declared fields" do
    it "declares only the id and friendly_id" do
      allow(described_class).to receive(:action_fields).and_return([])

      expect(json(described_class.show_properties(ct_model)).keys).to contain_exactly("id", "friendly_id")
    end
  end

  describe ".form_field_schema" do
    let(:model_with_virtual_enum) do
      Class.new do
        def self.columns_hash = {}

        def self.defined_enums
          {"virtual_status" => {"draft" => 0, "published" => 1}}
        end
      end
    end

    it "exposes enum values for a single-select field without a column" do
      field = Catalyst::Models::FormField.new(:virtual_status, :single_select)

      schema = described_class.form_field_schema(field, model_with_virtual_enum)

      expect(schema["enum"]).to eq(%w[draft published])
    end

    it "exposes enum values inside the items schema for a multi-select field without a column" do
      field = Catalyst::Models::FormField.new(:virtual_status, :multi_select)

      schema = described_class.form_field_schema(field, model_with_virtual_enum)

      expect(schema[:items][:enum]).to eq(%w[draft published])
    end
  end

  describe ".index_properties" do
    it "declares only the index columns" do
      keys = json(described_class.index_properties(ct_model)).keys

      expect(keys).to include("id", "name", "status")
      expect(keys).not_to include("price", "budget")
    end
  end

  describe ".filter_schema" do
    let(:properties) { json(described_class.filter_schema(ct_model)) }

    it "leaves out the search filter by default" do
      expect(properties.keys & %w[name search]).to be_empty
    end

    describe "with search" do
      def search_schema(*filters)
        index_action = Catalyst::Models::Action.find_by(ct_model, name: "index")
        allow(index_action).to receive(:filters).and_return(filters)
        json(described_class.filter_schema(ct_model, search: true))
      end

      def build_filter(columns, type, **options)
        Catalyst::Models::Filter.new(db_column_name: columns, filter_type: type, options:)
      end

      it "describes the search filter only as a text search, without its columns or placeholder" do
        text_search = {"search" => {"type" => "string", "description" => "Text search", "x-filter-type" => "search"}}

        expect(search_schema(build_filter([:email, {user: %i[first_name]}], :search, placeholder: "Email, Name"))).to eq(text_search)
        expect(search_schema(build_filter(:search_across, :search, filter_with: :search_across))).to eq(text_search)
      end

      it "keeps a filter on the same column as the search filter" do
        schema = search_schema(build_filter(%i[email name], :search), build_filter(:email, :string))

        expect(schema.transform_values { |filter| filter["x-filter-type"] }).to eq("search" => "search", "email" => "string")
      end

      it "gives the search key to the search filter over a filter called search" do
        schema = search_schema(build_filter(%i[name], :search), build_filter(:search, :string))

        expect(schema.transform_values { |filter| filter["x-filter-type"] }).to eq("search" => "search")
      end

      it "leaves out a search filter without columns or a scope" do
        expect(search_schema(build_filter([], :search))).to eq({})
      end
    end

    it "declares a multi select filter as an array of strings" do
      expect(properties["status"]).to include(
        "type" => "array", "items" => {"type" => "string"}, "x-filter-type" => "multi_select",
        "x-helper-method" => "select_options_for_demo_form_status"
      )
      expect(properties["status"]).not_to have_key("x-model-name")
    end

    it "declares range and date filters as from and to" do
      number = {"type" => "number"}
      date = {"type" => "string", "format" => "date", "pattern" => "^\\d{4}-\\d{2}-\\d{2}$"}

      expect(properties["age"]).to eq(
        "type" => "object", "description" => "Form Age (inclusive)", "x-filter-type" => "range",
        "properties" => {"from" => number, "to" => number}, "minProperties" => 1, "additionalProperties" => false
      )
      expect(properties["created_at"]).to include("type" => "object", "properties" => {"from" => date, "to" => date})
    end

    it "declares a range on a date column with dates" do
      filter = Catalyst::Models::Filter.new(db_column_name: :created_at, filter_type: :range, options: {})
      allow(Catalyst::Models::Action.find_by(ct_model, name: "index")).to receive(:filters).and_return([filter])

      expect(properties["created_at"].dig("properties", "from")).to include("format" => "date")
    end

    it "requires both ends when a scope reads the range" do
      filter = Catalyst::Models::Filter.new(db_column_name: :age, filter_type: :range, options: {filter_with: :custom_age_range})
      allow(Catalyst::Models::Action.find_by(ct_model, name: "index")).to receive(:filters).and_return([filter])

      expect(properties["age"]).to include("required" => %w[from to])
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
