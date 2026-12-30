require "rails_helper"

RSpec.describe "MCP nested lists and custom columns" do
  include McpHelpers

  let(:ct_model) { Catalyst::Mcp::Registry.find_model!("demo_form") }
  let(:show_action) { Catalyst::Models::Action.find_by(ct_model, name: "show") }
  let(:constant) { FactoryBot.create(:constant, name: "Alpha") }
  let(:demo_form) { FactoryBot.create(:demo_form).tap { |form| form.constant_maps.create!(constant:) } }
  let(:constant_maps) do
    {"constant_maps" => [{"id" => demo_form.constant_maps.first.id, "constant_id" => constant.id, "constant_name" => "Alpha"}]}
  end
  let(:nested_list) do
    proc do
      nested_form_field(:constant_maps) do
        field :constant_id
        field :name, field_type: :association, association_name: "constant", association_type: "belongs_to"
      end
    end
  end

  def section(display_if: nil, &)
    Catalyst::Models::Section.new("Section", show_action, ct_model, display_if, nil, nil, &)
  end

  def row(display_if: nil, &)
    Catalyst::Models::Row.new(show_action, ct_model, display_if, nil, &)
  end

  def nested_fields(entity)
    allow(ct_model).to receive(:available_fields).and_return({show: [entity], index: []}.with_indifferent_access)
    json(Catalyst::Mcp::RecordSerializer.show(demo_form, ct_model))["nested_fields"]
  end

  describe "nested lists" do
    it "returns a list in a section, with its associated fields" do
      expect(nested_fields(section(&nested_list))).to eq(constant_maps)
    end

    it "returns a list in a section inside a row" do
      list = nested_list
      expect(nested_fields(row { section("Inner", &list) })).to eq(constant_maps)
    end

    it "returns a list in a row inside a section" do
      list = nested_list
      expect(nested_fields(section { row { section("Inner", &list) } })).to eq(constant_maps)
    end

    it "returns a list in a nested form section inside a row" do
      list = nested_list
      expect(nested_fields(row { nested_form_section("Inner", &list) })).to eq(constant_maps)
    end

    it "leaves out a list in a hidden row" do
      list = nested_list
      expect(nested_fields(row(display_if: ->(_) { false }) { section("Inner", &list) })).to eq({})
    end

    it "leaves out a list in a hidden section inside a row" do
      list = nested_list
      expect(nested_fields(row { section("Inner", display_if: ->(_) { false }, &list) })).to eq({})
    end

    it "leaves out a hidden field of a list" do
      entity = section do
        nested_form_field(:constant_maps) do
          field :constant_id
          field :created_at, display_if: ->(_) { false }
        end
      end

      expect(nested_fields(entity)["constant_maps"].first.keys).to eq(%w[id constant_id])
    end

    it "loads the associated records of a list together" do
      demo_form.constant_maps.create!(constant: FactoryBot.create(:constant, name: "Beta"))
      demo_form.constant_maps.create!(constant: FactoryBot.create(:constant, name: "Gamma"))
      demo_form.reload
      entity = section(&nested_list)
      queries = []
      count = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?('FROM "constants"') }

      names = ActiveSupport::Notifications.subscribed(count, "sql.active_record") do
        nested_fields(entity)["constant_maps"].pluck("constant_name")
      end

      expect(names).to contain_exactly("Alpha", "Beta", "Gamma")
      expect(queries.size).to eq(1)
    end
  end

  describe "custom columns" do
    def column(name, **)
      Catalyst::Models::Column.new(name, field_type: :custom, helper_method: :tag_links, **)
    end

    def list_value(column)
      Catalyst::Mcp::RecordSerializer.fields(demo_form, ct_model, :index, visible: [column])[column.field_name.to_s]
    end

    before { demo_form.define_singleton_method(:label_for_export) { "a; b" } }

    it "reads a column through its export_method" do
      expect(list_value(column(:label_links, export_method: :label_for_export))).to eq("a; b")
    end

    it "reads the field itself when the record lacks the export_method" do
      expect(list_value(column(:age, export_method: :missing_method))).to eq(demo_form.age)
    end

    it "does not give an exported column the database column's type" do
      allow(ct_model).to receive(:available_fields)
        .and_return({index: [column(:age, export_method: :label_for_export), column(:price)]}.with_indifferent_access)
      properties = Catalyst::Mcp::ToolSchema.index_properties(ct_model)

      expect(properties["age"]).to eq({})
      expect(properties["price"]).to eq("type" => %w[number null])
    end
  end
end
