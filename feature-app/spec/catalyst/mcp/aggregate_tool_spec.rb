require "rails_helper"

RSpec.describe Catalyst::Mcp::Tools::Models::AggregateTool do
  include_context "with open MCP access"

  def aggregate(**args)
    call_mcp_tool("demo_form", "aggregate", **args)
  end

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
    expect(aggregate(function: "sum", column: "price", group_by: "status")["results"])
      .to eq("draft" => 30.75, "published" => 0.75)
  end

  it "counts a numeric column" do
    expect(aggregate(function: "count", column: "age")["result"]).to eq(3)
  end

  it "only aggregates records matching the filters" do
    expect(aggregate(function: "count", filters: {status: ["published"]})["result"]).to eq(1)
  end

  it "reports an aggregate that runs past the statement timeout" do
    allow_any_instance_of(ActiveRecord::Relation).to receive(:count).and_raise(ActiveRecord::QueryCanceled)

    result = aggregate(function: "count")

    expect(result["error"]).to eq("ArgumentError")
    expect(result["message"]).to include("took longer than", "narrow it")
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

    it "offers only the columns declared in the index to group by" do
      expect(properties[:group_by][:enum]).to include("id", "name", "status")
      expect(properties[:group_by][:enum]).not_to include("api_token")
    end
  end
end
