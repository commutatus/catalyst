require "rails_helper"

RSpec.describe Catalyst::Mcp::Tools::Models::AggregateTool do
  include_context "with open MCP access"

  let(:ct_model) { Catalyst::Model.find_by(name: "DemoForm") }

  def aggregate(**args)
    call_mcp_tool("demo_form", "aggregate", **args)
  end

  # Price shows only on active records, so list it in the index to make it summable.
  def list_price_in_index
    fields = ct_model.available_fields
    allow(ct_model).to receive(:available_fields)
      .and_return(fields.merge(index: fields[:index] + [Catalyst::Models::Column.new(:price)]))
  end

  def show_field(name) = Catalyst::Mcp::ToolSchema.action_fields(ct_model, :show).find { |field| field.field_name == name }

  before do
    FactoryBot.create(:demo_form, age: 20, price: 10.5)
    FactoryBot.create(:demo_form, age: 30, price: 20.25)
    FactoryBot.create(:demo_form, :published, age: 40, price: 0.75)
  end

  it "counts records" do
    expect(aggregate(function: "count")["result"]).to eq(3)
  end

  it "sums an integer column" do
    expect(aggregate(function: "sum", column: "age")["result"]).to eq(90)
  end

  it "sums a decimal column as a number, not a string" do
    list_price_in_index
    expect(aggregate(function: "sum", column: "price")["result"]).to eq(31.5)
  end

  it "averages a column" do
    expect(aggregate(function: "avg", column: "age")["result"]).to eq(30.0)
  end

  it "finds the minimum and maximum of a column" do
    expect(aggregate(function: "min", column: "age")["result"]).to eq(20)
    expect(aggregate(function: "max", column: "age")["result"]).to eq(40)
  end

  it "counts records per group" do
    expect(aggregate(function: "count", group_by: "status")["results"]).to eq("draft" => 2, "published" => 1)
  end

  it "sums a decimal column per group as numbers" do
    list_price_in_index
    expect(aggregate(function: "sum", column: "price", group_by: "status")["results"])
      .to eq("draft" => 30.75, "published" => 0.75)
  end

  it "counts a numeric column" do
    expect(aggregate(function: "count", column: "age")["result"]).to eq(3)
  end

  it "sums a money field through its cents column" do
    DemoForm.update_all(budget_cents: 100)

    expect(aggregate(function: "sum", column: "budget_cents")["result"]).to eq(300)
  end

  it "only aggregates records matching the filters" do
    expect(aggregate(function: "count", filters: {status: ["published"]})["result"]).to eq(1)
  end

  it "rejects unknown filters and reversed ranges" do
    expect(aggregate(function: "count", filters: {stauts: ["draft"]})["message"]).to start_with("Unknown filters for DemoForm: stauts. Allowed: search, status")
    expect(aggregate(function: "count", filters: {age: {from: 20, to: 10}})["message"]).to eq("Invalid range for age: from is after to")
  end

  describe "search" do
    it "offers the search filter" do
      expect(mcp_tool("demo_form", "aggregate").input_schema.to_h.dig(:properties, :filters, :properties)).to include(:search)
    end

    it "only aggregates records matching the search" do
      FactoryBot.create(:demo_form, name: "Alpha plan", age: 50)

      expect(aggregate(function: "sum", column: "age", filters: {search: "alpha"})["result"]).to eq(50)
    end

    it "sums equal values of every record when searching association columns" do
      user = FactoryBot.create(:user, first_name: "Zelda")
      FactoryBot.create_list(:demo_form, 2, user:, age: 50)
      filter = Catalyst::Models::Filter.new(db_column_name: [:name, {user: [:first_name]}], filter_type: :search)
      allow(Catalyst::Models::Action.find_by(ct_model, name: "index")).to receive(:filters).and_return([filter])

      expect(aggregate(function: "sum", column: "age", filters: {search: "zelda"})["result"]).to eq(100)
      expect(aggregate(function: "count", group_by: "status", filters: {search: "zelda"})["results"]).to eq("draft" => 2)
    end
  end

  describe "columns the pages don't show for every record" do
    it "rejects a column only shown for some records" do
      expect(aggregate(function: "sum", column: "price")["message"]).to eq("Invalid column: price")
    end

    it "rejects a numeric column no page declares" do
      expect(aggregate(function: "sum", column: "position")["message"]).to eq("Invalid column: position")
    end

    it "rejects a show field hidden from the user" do
      allow(show_field(:age)).to receive(:display_if).and_return(->(_record) { false })

      expect(aggregate(function: "sum", column: "age")["message"]).to eq("Invalid column: age")
    end
  end

  describe "invalid requests" do
    it "requires a column for sum" do
      expect(aggregate(function: "sum")["message"]).to eq("Column '' is required for sum function")
    end

    it "rejects a non-numeric column" do
      expect(aggregate(function: "sum", column: "name")["message"]).to eq("Column 'name' must be numeric for sum function")
    end

    it "rejects a count over a column that is not a numeric column of the model" do
      expect(aggregate(function: "count", column: "(select 1)")["message"]).to eq("Column '(select 1)' must be numeric for count function")
    end

    it "rejects grouping by something that is not a column of the model" do
      expect(aggregate(function: "count", group_by: "name) FROM demo_forms --")["message"])
        .to eq("Invalid group_by column: name) FROM demo_forms --")
    end

    it "rejects grouping by a column the index does not declare" do
      expect(aggregate(function: "count", group_by: "api_token")["message"]).to eq("Invalid group_by column: api_token")
    end

    it "rejects an unknown function" do
      expect(aggregate(function: "median", column: "age")["message"]).to eq("Invalid aggregate function: median")
    end
  end

  describe "input schema" do
    let(:properties) { mcp_tool("demo_form", "aggregate").input_schema.to_h[:properties] }

    it "offers only numeric non-id columns to aggregate" do
      expect(properties[:column][:enum]).to include("age", "price", "budget_cents")
      expect(properties[:column][:enum]).not_to include("id", "name", "user_id")
    end

    it "offers only columns behind a field the index or show page declares" do
      expect(properties[:column][:enum]).not_to include("position")
    end

    it "offers only the columns declared in the index to group by" do
      expect(properties[:group_by][:enum]).to include("id", "name", "status")
      expect(properties[:group_by][:enum]).not_to include("api_token")
    end
  end
end
