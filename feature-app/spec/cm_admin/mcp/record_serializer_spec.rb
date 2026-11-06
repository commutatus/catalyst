require "rails_helper"

RSpec.describe CmAdmin::Mcp::RecordSerializer do
  include McpHelpers

  let(:cm_model) { CmAdmin::Mcp::Registry.find_model!("demo_form") }
  let(:demo_form) { FactoryBot.create(:demo_form, :with_currency, price: 12.5, budget_cents: 2500) }

  describe ".fields" do
    it "returns decimals as numbers" do
      expect(json(described_class.fields(demo_form, cm_model, :show))["price"]).to eq(12.5)
    end

    it "adds the id when it is not a declared field" do
      name_field = CmAdmin::Mcp::ToolSchema.action_fields(cm_model, :index).find { |field| field.field_name == :name }
      allow(CmAdmin::Mcp::ToolSchema).to receive(:action_fields).and_return([name_field])

      expect(described_class.fields(demo_form, cm_model, :index)).to eq("name" => demo_form.name, "id" => demo_form.id)
    end

    it "returns the record's columns, with decimals as numbers, when no fields are declared" do
      allow(CmAdmin::Mcp::ToolSchema).to receive(:action_fields).and_return([])
      row = json(described_class.fields(demo_form, cm_model, :index))

      expect(row).to include("id" => demo_form.id, "name" => demo_form.name, "price" => 12.5)
    end

    it "leaves out credential columns when no fields are declared" do
      allow(CmAdmin::Mcp::ToolSchema).to receive(:action_fields).and_return([])

      expect(json(described_class.fields(demo_form, cm_model, :index))).not_to have_key("api_token")
    end
  end

  describe ".show" do
    let(:show) { json(described_class.show(demo_form, cm_model)) }

    it "returns money as cents and currency" do
      expect(show["budget"]).to eq("cents" => 2500, "currency_iso" => demo_form.budget.currency.iso_code)
    end

    it "returns a field of an associated record" do
      expect(show["currency_short_code"]).to eq("INR")
    end

    it "returns enums by name" do
      expect(show["status"]).to eq("draft")
    end

    it "returns an empty nested_fields when the model declares none" do
      expect(show["nested_fields"]).to eq({})
    end

    it "returns the formatted_id as friendly_id" do
      demo_form.update!(formatted_id: "DF-7")

      expect(show["friendly_id"]).to eq("DF-7")
    end

    it "returns nil for a field that cannot be read" do
      allow(demo_form).to receive(:age).and_raise(StandardError)

      expect(show["age"]).to be_nil
    end

    it "returns money cents as a number when Money uses infinite precision" do
      Money.default_infinite_precision = true
      budget = json(described_class.show(demo_form.reload, cm_model))["budget"]

      expect(budget["cents"]).to eq(2500)
    ensure
      Money.default_infinite_precision = false
    end
  end
end
