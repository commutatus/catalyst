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

  describe "range and date filters in the described formats" do
    before do
      [10, 15, 20, 30].each do |number|
        FactoryBot.create(:demo_form, name: number.to_s, age: number, created_at: Time.zone.local(2026, 1, number, 12))
      end
    end

    def names(filters) = list(filters:)["data"].pluck("name")

    it "accepts a full range, an open range and one value" do
      expect(names(age: "10 to 20")).to contain_exactly("10", "15", "20")
      expect(names(age: "20 to ")).to contain_exactly("20", "30")
      expect(names(age: " to 15")).to contain_exactly("10", "15")
      expect(names(age: "10")).to eq(["10"])
    end

    it "accepts a full date range, an open range and one day" do
      expect(names(created_at: "2026-01-10 to 2026-01-20")).to contain_exactly("10", "15", "20")
      expect(names(created_at: "2026-01-20 to ")).to contain_exactly("20", "30")
      expect(names(created_at: " to 2026-01-15")).to contain_exactly("10", "15")
      expect(names(created_at: "2026-01-10")).to eq(["10"])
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

  it "returns the declared index fields of each record" do
    demo_form = FactoryBot.create(:demo_form, name: "Quarterly plan")

    expect(list["data"]).to contain_exactly(a_hash_including("id" => demo_form.id, "name" => "Quarterly plan"))
  end

  it "returns no records when there are none" do
    expect(list).to include("data" => [], "pagination" => a_hash_including("total_count" => 0, "has_more" => false))
  end
end
