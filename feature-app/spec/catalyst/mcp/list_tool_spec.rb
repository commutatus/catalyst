require "rails_helper"

RSpec.describe Catalyst::Mcp::Tools::Models::ListTool do
  include_context "with open MCP access"

  def list(**args)
    call_mcp_tool("demo_form", "list", **args)
  end

  describe "pagination" do
    before { FactoryBot.create_list(:demo_form, 3) }

    it "returns the first page and says there are more" do
      result = list(per_page: 2)

      expect(result["data"].size).to eq(2)
      expect(result["pagination"]).to eq(
        "current_page" => 1, "per_page" => 2, "total_count" => 3, "total_pages" => 2, "has_more" => true
      )
    end

    it "returns the last page without more pages" do
      result = list(per_page: 2, page: 2)

      expect(result["data"].size).to eq(1)
      expect(result["pagination"]).to include("current_page" => 2, "has_more" => false)
    end

    it "caps per_page at 100" do
      expect(list(per_page: 500)["pagination"]["per_page"]).to eq(100)
    end

    it "defaults to 20 per page" do
      expect(list["pagination"]["per_page"]).to eq(20)
    end
  end

  describe "range and date filters" do
    before do
      truncate_tables!("demo_forms")
      [10, 15, 20, 30].each do |number|
        FactoryBot.create(:demo_form, name: number.to_s, age: number, created_at: Time.zone.local(2026, 1, number, 12))
      end
    end

    def names(filters) = list(filters:)["data"].pluck("name")

    def schema_errors(filters)
      tool = Catalyst::Mcp::Server.tools.find { |mcp_tool| mcp_tool.tool_name == "demo_form_list" }
      tool.input_schema.validate_arguments(filters:)
      nil
    rescue MCP::Tool::InputSchema::ValidationError => e
      e.message
    end

    it "filters numbers by both ends, one end, or an exact value" do
      expect(names(age: {from: 10, to: 20})).to contain_exactly("10", "15", "20")
      expect(names(age: {from: 20})).to contain_exactly("20", "30")
      expect(names(age: {to: 15})).to contain_exactly("10", "15")
      expect(names(age: {from: 10, to: 10})).to eq(["10"])
    end

    it "takes zero, negative and decimal numbers" do
      expect(names(age: {from: 0, to: 10})).to eq(["10"])
      expect(names(age: {from: -5, to: 10.5})).to eq(["10"])
    end

    it "includes the whole last day" do
      FactoryBot.create(:demo_form, name: "late", age: 1, created_at: Time.zone.local(2026, 1, 20, 23, 59, 59))

      expect(names(created_at: {from: "2026-01-20", to: "2026-01-20"})).to contain_exactly("20", "late")
    end

    it "filters dates by both ends, one end, or an exact day" do
      expect(names(created_at: {from: "2026-01-10", to: "2026-01-20"})).to contain_exactly("10", "15", "20")
      expect(names(created_at: {from: "2026-01-20"})).to contain_exactly("20", "30")
      expect(names(created_at: {to: "2026-01-15"})).to contain_exactly("10", "15")
      expect(names(created_at: {from: "2026-01-10", to: "2026-01-10"})).to eq(["10"])
    end

    it "passes a range to a custom scope the way the index page does" do
      filter = Catalyst::Models::Filter.new(db_column_name: :age, filter_type: :range, options: {filter_with: :in_age_range})
      allow(Catalyst::Models::Action.find_by(Catalyst::Model.find_by(name: "DemoForm"), name: "index")).to receive(:filters).and_return([filter])

      without_partial_double_verification do
        allow(DemoForm).to receive(:in_age_range) { |value| DemoForm.ct_range_filter_condition(column: :age, value:) }

        expect(names(age: {from: 10, to: 20})).to contain_exactly("10", "15", "20")
        expect(names(age: {from: 20})).to contain_exactly("20", "30")
        expect(names(age: {to: 15})).to contain_exactly("10", "15")
        ["10 to 20", "20 to ", " to 15"].each { |value| expect(DemoForm).to have_received(:in_age_range).with(value, any_args) }
      end
    end

    it "accepts only the declared format" do
      expect(schema_errors(age: {from: 10}, created_at: {from: "2026-01-10", to: "2026-01-20"})).to be_nil

      [
        {age: "10 to 20"}, {age: {}}, {age: {from: "10"}}, {age: {min: 10}},
        {created_at: "2026-01-10"}, {created_at: {from: ""}}, {created_at: {from: "10 Jan 2026"}}
      ].each { |filters| expect(schema_errors(filters)).to start_with("Invalid arguments"), filters.inspect }
    end

    it "rejects a range that ends before it starts" do
      expect(list(filters: {age: {from: 20, to: 10}})["message"]).to eq("Invalid range for age: from is after to")
      expect(list(filters: {created_at: {from: "2026-01-20", to: "2026-01-10"}})["message"])
        .to eq("Invalid range for created_at: from is after to")
    end

    it "rejects a date that doesn't exist" do
      expect(list(filters: {created_at: {from: "2026-02-30"}}))
        .to include("message" => "Invalid date for created_at")
    end
  end

  describe "sorting" do
    let!(:newer) { FactoryBot.create(:demo_form, created_at: 1.day.ago) }
    let!(:older) { FactoryBot.create(:demo_form, created_at: 2.days.ago) }

    it "sorts ascending" do
      expect(list(sort_column: "created_at", sort_direction: "asc")["data"].pluck("id")).to eq([older.id, newer.id])
    end

    it "sorts descending" do
      expect(list(sort_column: "created_at", sort_direction: "desc")["data"].pluck("id")).to eq([newer.id, older.id])
    end

    it "ignores a column that does not exist" do
      expect(list(sort_column: "nope")["data"].size).to eq(2)
    end

    it "ignores a real column that is not declared for sorting" do
      FactoryBot.create(:demo_form, api_token: "zzz")
      FactoryBot.create(:demo_form, api_token: "aaa")

      expect(list(sort_column: "api_token", sort_direction: "asc")["data"].pluck("id")).to eq(list["data"].pluck("id"))
    end

    it "uses the default sort without a sort column" do
      newer.touch

      expect(list["data"].pluck("id")).to eq([newer.id, older.id])
    end

    it "names the default sort in the tool schema" do
      description = mcp_tool("demo_form", "list").input_schema.to_h.dig(:properties, :sort_column, :description)

      expect(description).to eq("Column to sort by (default: created_at desc)")
    end

    context "with other sort columns" do
      let(:demo_form_model) { Catalyst::Mcp::Registry.find_model!("demo_form") }

      def declare_sort(**options)
        allow(demo_form_model).to receive(:sort_columns).and_return([Catalyst::Models::Sort.new(**options)])
      end

      it "sorts by an association column" do
        newer.user.update_columns(email: "a@example.test")
        older.user.update_columns(email: "b@example.test")
        declare_sort(column: "user_email")

        expect(list(sort_column: "user_email", sort_direction: "asc")["data"].pluck("id")).to eq([newer.id, older.id])
        expect(list(sort_column: "user_email", sort_direction: "desc")["data"].pluck("id")).to eq([older.id, newer.id])
      end

      it "sorts by a has_many column" do
        newer.constants << FactoryBot.create(:constant, name: "Alpha")
        older.constants << FactoryBot.create(:constant, name: "Beta")
        declare_sort(column: "constants_name")

        result = list(sort_column: "constants_name", sort_direction: "desc")

        expect(result["data"].pluck("id")).to eq([older.id, newer.id])
        expect(result["pagination"]["total_count"]).to eq(2)
      end

      it "uses the sort_with scope" do
        newer.update_columns(price: nil)
        older.update_columns(price: 10)
        without_partial_double_verification do
          allow(DemoForm).to receive(:sort_by_price_nulls_first) { |direction| DemoForm.order(Arel.sql("price #{direction} NULLS FIRST")) }
        end
        declare_sort(column: "price", sort_with: :sort_by_price_nulls_first)

        expect(list(sort_column: "price", sort_direction: "desc")["data"].pluck("id")).to eq([newer.id, older.id])
      end
    end

    context "when some records have no value in the sort column" do
      let!(:cheap) { FactoryBot.create(:demo_form, price: 10) }
      let!(:expensive) { FactoryBot.create(:demo_form, price: 500) }

      before do
        DemoForm.where(id: [newer.id, older.id]).update_all(price: nil)
        demo_form_model = Catalyst::Mcp::Registry.find_model!("demo_form")
        allow(demo_form_model).to receive(:sort_columns).and_return([Catalyst::Models::Sort.new(column: "price")])
      end

      it "lists them last when sorting descending" do
        ids = list(sort_column: "price", sort_direction: "desc")["data"].pluck("id")

        expect(ids.first(2)).to eq([expensive.id, cheap.id])
        expect(ids.last(2)).to contain_exactly(newer.id, older.id)
      end

      it "lists them last when sorting ascending" do
        ids = list(sort_column: "price", sort_direction: "asc")["data"].pluck("id")

        expect(ids.first(2)).to eq([cheap.id, expensive.id])
        expect(ids.last(2)).to contain_exactly(newer.id, older.id)
      end
    end
  end

  describe "filters" do
    let!(:draft) { FactoryBot.create(:demo_form) }
    let!(:published) { FactoryBot.create(:demo_form, :published) }

    it "returns only matching records" do
      result = list(filters: {status: ["published"]})

      expect(result["data"].pluck("id")).to eq([published.id])
      expect(result["pagination"]["total_count"]).to eq(1)
    end
  end

  describe "filter values" do
    it "ignores blank values" do
      form = FactoryBot.create(:demo_form)

      expect(list(filters: {status: [], search: nil})["data"].pluck("id")).to eq([form.id])
    end

    it "rejects filters that are not an object" do
      expect(list(filters: "status=draft")["message"]).to eq("filters must be an object")
    end
  end

  describe "search" do
    let!(:alpha) { FactoryBot.create(:demo_form, name: "Alpha plan", email: "one@example.com") }
    let!(:beta) { FactoryBot.create(:demo_form, name: "Beta plan", email: "alpha@example.com") }

    def stub_filters(*filters)
      index_action = Catalyst::Models::Action.find_by(Catalyst::Model.find_by(name: "DemoForm"), name: "index")
      allow(index_action).to receive(:filters).and_return(filters)
    end

    def build_filter(columns, type, **options)
      Catalyst::Models::Filter.new(db_column_name: columns, filter_type: type, options:)
    end

    def stub_scope(name, &)
      without_partial_double_verification { allow(DemoForm).to receive(name, &) }
    end

    def ids(filters) = list(filters:)["data"].pluck("id")

    it "offers the search filter" do
      expect(mcp_tool("demo_form", "list").input_schema.to_h.dig(:properties, :filters, :properties)).to include(:search)
    end

    it "returns only records matching the search" do
      expect(ids(search: "alpha")).to eq([alpha.id])
    end

    it "rejects the first search column as a key" do
      expect(list(filters: {name: "alpha"})["message"]).to start_with("Unknown filters for DemoForm: name. Allowed: search, status")
    end

    it "allows search only when the model offers it" do
      stub_filters(build_filter([], :search), build_filter(:email, :string))

      expect(list(filters: {search: "alpha"})["message"]).to eq("Unknown filters for DemoForm: search. Allowed: email")
    end

    it "applies both the search and a filter on its first column" do
      stub_filters(build_filter(%i[email name], :search), build_filter(:email, :string))

      expect(ids(search: "alpha")).to contain_exactly(alpha.id, beta.id)
      expect(ids(email: "alpha")).to eq([beta.id])
      expect(ids(search: "plan", email: "one")).to eq([alpha.id])
    end

    describe "with a filter called search" do
      let(:search_column_filter) { build_filter(:search, :string, filter_with: :email_search) }

      before { stub_scope(:email_search) { |value| DemoForm.where(email: value) } }

      it "searches when the model has a search filter" do
        stub_filters(search_column_filter, build_filter(%i[name], :search))

        expect(ids(search: "alpha")).to eq([alpha.id])
      end

      it "applies that filter when no search is offered" do
        stub_filters(search_column_filter)
        expect(ids(search: "alpha@example.com")).to eq([beta.id])

        stub_filters(build_filter([], :search), search_column_filter)
        expect(ids(search: "alpha@example.com")).to eq([beta.id])
      end
    end

    it "searches through a filter_with scope" do
      stub_scope(:search_across) { |value| DemoForm.where("email ILIKE ?", "%#{value}%") }
      stub_filters(build_filter(:search_across, :search, filter_with: :search_across))

      expect(ids(search: "alpha")).to eq([beta.id])
    end
  end

  it "returns the declared index fields of each record" do
    demo_form = FactoryBot.create(:demo_form, name: "Quarterly plan")

    expect(list["data"]).to contain_exactly(a_hash_including("id" => demo_form.id, "name" => "Quarterly plan"))
  end

  it "loads the records its columns read from together" do
    FactoryBot.create_list(:demo_form, 3, :with_currency)
    column = Catalyst::Models::Column.new(:short_code, field_type: :association, association_name: "currency", association_type: "belongs_to")
    allow(Catalyst::Mcp::RecordSerializer).to receive(:visible_fields).and_return([column])
    queries = []
    count = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?('FROM "constants"') }

    data = ActiveSupport::Notifications.subscribed(count, "sql.active_record") { list["data"] }

    expect(data.pluck("currency_short_code")).to eq(%w[INR INR INR])
    expect(queries.size).to eq(1)
  end

  it "returns no records when there are none" do
    expect(list).to include("data" => [], "pagination" => a_hash_including("total_count" => 0, "has_more" => false))
  end
end
