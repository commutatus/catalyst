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
    before do
      [10, 20, 30].each do |number|
        FactoryBot.create(:demo_form, name: number.to_s, age: number, created_at: Time.zone.local(2026, 1, number, 12))
      end
    end

    def names(filters) = list(filters:)["data"].pluck("name")

    it "rejects a badly formatted number range" do
      ["10-20", ">15", "10 to", "10 to 20 to 30", {from: 10, to: 20}].each do |value|
        expect(list(filters: {age: value})).to include(
          "error" => "ArgumentError",
          "message" => a_string_starting_with("Invalid value for age: ").and(ending_with(
            "Use a range such as '10 to 20', '10 to ' or ' to 20' (keep the space), or one value such as '10'"
          ))
        )
      end
    end

    it "rejects a badly formatted date range" do
      ["2026-01-10/2026-01-20", "last week", "2026-02-30", 20].each do |value|
        expect(list(filters: {created_at: value})["message"]).to start_with("Invalid value for created_at: ")
      end
    end

    it "accepts ranges, open ranges and one value" do
      expect(names(age: "10 to 20")).to contain_exactly("10", "20")
      expect(names(age: "20 to ")).to contain_exactly("20", "30")
      expect(names(age: " to 20")).to contain_exactly("10", "20")
      expect(names(age: "20")).to eq(["20"])
      expect(names(created_at: "2026-01-10 to 2026-01-20")).to contain_exactly("10", "20")
      expect(names(created_at: "2026-01-10T00:00 to 2026-01-10T18:00")).to eq(["10"])
      expect(names(created_at: "2026-01-20")).to eq(["20"])
    end

    it "accepts a plain number as an exact value" do
      expect(names(age: 20)).to eq(["20"])
    end

    it "ignores blank values" do
      expect(names(age: "", status: [], search: nil)).to contain_exactly("10", "20", "30")
    end

    it "leaves the format to the scope of a filter_with filter" do
      filter = Catalyst::Models::Filter.new(db_column_name: :age, filter_type: :range, options: {filter_with: :older_than})
      allow(Catalyst::Models::Action.find_by(Catalyst::Model.find_by(name: "DemoForm"), name: "index")).to receive(:filters).and_return([filter])
      without_partial_double_verification do
        allow(DemoForm).to receive(:older_than) { |value| DemoForm.where(age: value.delete(">").to_i..) }
      end

      expect(names(age: ">20")).to contain_exactly("20", "30")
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

  it "returns no records when there are none" do
    expect(list).to include("data" => [], "pagination" => a_hash_including("total_count" => 0, "has_more" => false))
  end
end
