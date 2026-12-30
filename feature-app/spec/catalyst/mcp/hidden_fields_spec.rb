require "rails_helper"

RSpec.describe "Fields hidden from MCP" do
  include_context "with open MCP access"

  let(:ct_model) { Catalyst::Mcp::Registry.find_model!("demo_form") }
  let(:show_action) { Catalyst::Models::Action.find_by(ct_model, name: "show") }
  let(:index_action) { Catalyst::Models::Action.find_by(ct_model, name: "index") }
  let(:demo_form) { FactoryBot.create(:demo_form, name: "Alpha form", email: "alpha@example.org", age: 30) }

  def column(name, **)
    Catalyst::Models::Column.new(name, **)
  end

  def filter(name, type)
    Catalyst::Models::Filter.new(db_column_name: name, filter_type: type)
  end

  def section(&)
    Catalyst::Models::Section.new("Section", show_action, ct_model, nil, nil, nil, &)
  end

  def declare(index: [column(:name)], show: [])
    allow(ct_model).to receive(:available_fields).and_return({index:, show:}.with_indifferent_access)
  end

  def show
    json(Catalyst::Mcp::RecordSerializer.show(demo_form, ct_model))
  end

  describe "mcp: false" do
    it "leaves a column out of list rows and the output schema" do
      demo_form
      declare(index: [column(:name), column(:email, mcp: false)])

      expect(call_mcp_tool("demo_form", "list")["data"].flat_map(&:keys).uniq).to contain_exactly("id", "name")
      expect(Catalyst::Mcp::ToolSchema.index_properties(ct_model).keys).to contain_exactly("id", "name")
    end

    it "leaves a show field in a row out of the record and the output schema" do
      row = Catalyst::Models::Row.new(show_action, ct_model, nil, nil) do
        section("Inner") do
          field :name
          field :email, mcp: false
        end
      end
      declare(show: [row])

      expect(show["name"]).to eq("Alpha form")
      expect(show).not_to have_key("email")
      expect(Catalyst::Mcp::ToolSchema.show_properties(ct_model)).not_to have_key("email")
    end

    it "hides a field on both pages when one of them hides it" do
      declare(index: [column(:name), column(:email)], show: [section { field :email, mcp: false }])

      expect(Catalyst::Mcp::ToolSchema.index_properties(ct_model)).not_to have_key("email")
    end

    it "leaves out a nested list" do
      declare(show: [section { nested_form_field(:constant_maps, mcp: false) { field :constant_id } }])

      expect(show["nested_fields"]).to eq({})
    end

    it "leaves out a field of a nested list" do
      demo_form.constant_maps.create!(constant: FactoryBot.create(:constant))
      list = section do
        nested_form_field(:constant_maps) do
          field :constant_id
          field :mappable_type, mcp: false
        end
      end
      declare(show: [list])

      expect(show["nested_fields"]["constant_maps"].first.keys).to eq(%w[id constant_id])
    end

    it "does not filter, search or sort by a hidden column" do
      allow(index_action).to receive(:filters).and_return([filter(%i[name email], :search), filter(:email, :string), filter(:age, :range)])
      demo_form
      declare(index: [column(:name), column(:email, mcp: false)])
      schema = Catalyst::Mcp::ToolSchema.filter_schema(ct_model, search: true)

      expect(schema.keys).to contain_exactly("search", "age")
      expect(call_mcp_tool("demo_form", "list", filters: {search: "example.org"})["data"]).to eq([])
      expect(call_mcp_tool("demo_form", "list", filters: {search: "alpha form"})["data"].size).to eq(1)
      allow(ct_model).to receive(:sort_columns).and_return([Catalyst::Models::Sort.new(column: :email), Catalyst::Models::Sort.new(column: :name)])
      expect(Catalyst::Mcp::ToolSchema.sort_columns(ct_model)).to eq(["name"])
    end

    it "drops the search when every searched column is hidden" do
      allow(index_action).to receive(:filters).and_return([filter([:email], :search)])
      declare(index: [column(:email, mcp: false)])

      expect(Catalyst::Mcp::ToolSchema.filter_schema(ct_model, search: true)).to eq({})
    end

    it "does not aggregate a hidden column" do
      declare(index: [column(:name), column(:age, mcp: false)], show: [section { field :price }])
      tool = Catalyst::Mcp::Tools::Models::AggregateTool

      expect(tool.send(:declared_numeric_columns, ct_model, DemoForm)).to eq(["price"])
      expect(tool.send(:group_columns, ct_model, DemoForm)).to contain_exactly("id", "name")
    end
  end

  describe "custom fields" do
    before do
      Catalyst::CustomHelper.module_eval do
        def short_email_for_spec(record, field_name) = tag.span("ends in #{record.send(field_name).last(4)}")
      end
      Catalyst::Current.reset
    end

    after { Catalyst::CustomHelper.remove_method(:short_email_for_spec) }

    it "returns the text a show field's helper displays" do
      declare(show: [section { field :email, field_type: :custom, helper_method: :short_email_for_spec }])

      expect(show["email"]).to eq("ends in .org")
    end

    it "returns the text a column's helper displays" do
      demo_form
      declare(index: [column(:email, field_type: :custom, helper_method: :short_email_for_spec)])

      expect(call_mcp_tool("demo_form", "list")["data"].pluck("email")).to eq(["ends in .org"])
    end

    it "returns nothing when the helper fails" do
      declare(show: [section { field :email, field_type: :custom, helper_method: :missing_helper_for_spec }])

      expect(show["email"]).to be_nil
    end

    it "does not group by the stored values of a column with a helper" do
      declare(index: [column(:name), column(:email, field_type: :custom, helper_method: :short_email_for_spec)])

      expect(Catalyst::Mcp::Tools::Models::AggregateTool.send(:group_columns, ct_model, DemoForm)).to contain_exactly("id", "name")
    end
  end
end
