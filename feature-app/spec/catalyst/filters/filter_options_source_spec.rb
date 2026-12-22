# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Filter options source" do
  it "rejects the removed collection option" do
    expect {
      Catalyst::Models::Filter.new(db_column_name: :status, filter_type: :single_select, options: {collection: %w[a b]})
    }.to raise_error(ArgumentError, /collection option is no longer supported/)
  end

  describe "auto-generated column filters" do
    after { Catalyst::Model.delete_entity("AutoFilterForm") }

    let(:index_filters) do
      model = Class.new(ApplicationRecord) do
        self.table_name = "demo_forms"
        enum :status, {draft: 0, published: 1}

        catalyst do
          actions only: %i[index]
          index do
            column :status
            column :is_active
          end
        end
      end
      stub_const("AutoFilterForm", model)
      Catalyst.initialize_pending_model(model)

      ct_model = Catalyst::Model.find_by(name: "AutoFilterForm")
      ct_model.available_actions.find { |action| action.name.to_s == "index" }.filters
    end

    it "uses the built-in boolean helper for boolean columns" do
      filter = index_filters.find { |f| f.db_column_name.to_s == "is_active" }

      expect(filter.helper_method).to eq(:ct_boolean_filter_options)
    end

    it "leaves enum column options to be resolved at render time" do
      filter = index_filters.find { |f| f.db_column_name.to_s == "status" }

      expect(filter.filter_type).to eq(:multi_select)
      expect(filter.helper_method).to be_nil
    end
  end

  it "exposes only the helper method in the MCP filter schema" do
    filter = Catalyst::Models::Filter.new(db_column_name: :is_featured, filter_type: :single_select,
      options: {helper_method: :ct_boolean_filter_options})

    schema = Catalyst::Mcp::ToolSchema.send(:build_filter_schema, filter, "is_featured")

    expect(schema["x-helper-method"]).to eq("ct_boolean_filter_options")
    expect(schema).not_to have_key("x-collection")
  end

  it "exposes enum values in the MCP filter schema for enum filters without a helper" do
    filter = Catalyst::Models::Filter.new(db_column_name: :status, filter_type: :multi_select)

    schema = Catalyst::Mcp::ToolSchema.send(:build_filter_schema, filter, "status", DemoForm)

    expect(schema[:items][:enum]).to eq(DemoForm.statuses.keys)
  end

  it "resolves built-in filter helpers through MCP option lookup" do
    role = Catalyst::Testing::Roles.build(LeaveRequest => %i[index])
    allow(::Current).to receive(:user).and_return(FactoryBot.create(:user, ct_role: role))
    result = JSON.parse(
      Catalyst::Mcp::Tools::Global::FetchOptionsTool.call(helper_method: "ct_boolean_filter_options").content.first[:text]
    )

    expect(result["options"]).to eq([{"label" => "Yes", "value" => "true"}, {"label" => "No", "value" => "false"}])
  end
end
