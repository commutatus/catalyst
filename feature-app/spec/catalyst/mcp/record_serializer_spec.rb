require "rails_helper"

RSpec.describe Catalyst::Mcp::RecordSerializer do
  include McpHelpers

  let(:ct_model) { Catalyst::Mcp::Registry.find_model!("demo_form") }
  let(:demo_form) { FactoryBot.create(:demo_form, :with_currency, price: 12.5, budget_cents: 2500) }

  describe ".fields" do
    it "returns decimals as numbers" do
      expect(json(described_class.fields(demo_form, ct_model, :show))["price"]).to eq(12.5)
    end

    it "adds the id when it is not a declared field" do
      name_field = Catalyst::Mcp::ToolSchema.action_fields(ct_model, :index).find { |field| field.field_name == :name }
      allow(Catalyst::Mcp::ToolSchema).to receive(:action_fields).and_return([name_field])

      expect(described_class.fields(demo_form, ct_model, :index)).to eq("name" => demo_form.name, "id" => demo_form.id)
    end
  end

  describe ".show" do
    let(:show) { json(described_class.show(demo_form, ct_model)) }

    it "returns money as cents and currency" do
      expect(show["budget"]).to eq("cents" => 2500, "currency_iso" => demo_form.budget.currency.iso_code)
    end

    it "returns a field of an associated record" do
      expect(show["currency_short_code"]).to eq("INR")
    end

    it "returns enums by name" do
      expect(show["status"]).to eq("draft")
    end

    it "returns declared nested fields as empty lists when the record has none" do
      expect(show["nested_fields"]).to eq("constant_maps" => [])
    end

    it "returns the formatted_id as friendly_id" do
      demo_form.update!(formatted_id: "DF-7")

      expect(show["friendly_id"]).to eq("DF-7")
    end

    it "returns the show page title as record_title" do
      expect(show["record_title"]).to eq(demo_form.name)
    end

    it "does not fall back to the numeric database id in record_title" do
      record = double(id: 42)

      expect(described_class.record_title(record, ct_model)).to eq(ct_model.formatted_name)
    end

    it "includes record_url in nested field rows" do
      FactoryBot.create(:constant_map, mappable: demo_form, constant: FactoryBot.create(:constant))

      expect(show.dig("nested_fields", "constant_maps", 0)).to have_key("record_url")
    end

    it "resolves association fields in nested field rows" do
      constant = FactoryBot.create(:constant, name: "Nested Alpha")
      FactoryBot.create(:constant_map, mappable: demo_form, constant:)

      expect(show.dig("nested_fields", "constant_maps", 0, "constant_name")).to eq("Nested Alpha")
    end

    it "returns nil for a field that cannot be read" do
      allow(demo_form).to receive(:age).and_raise(StandardError)

      expect(show["age"]).to be_nil
    end

    it "returns money cents as a number when Money uses infinite precision" do
      Money.default_infinite_precision = true
      budget = json(described_class.show(demo_form.reload, ct_model))["budget"]

      expect(budget["cents"]).to eq(2500)
    ensure
      Money.default_infinite_precision = false
    end
  end
end
