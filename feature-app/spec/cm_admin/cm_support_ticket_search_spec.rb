require "rails_helper"

RSpec.describe Catalyst::SupportTicket, type: :model do
  describe ".search_query" do
    it "escapes query input in the case-insensitive search predicates" do
      sql = described_class.search_query("' OR 1=1 --").to_sql

      expect(sql).to include("ILIKE '%'' OR 1=1 --%'")
      expect(sql).not_to include("ILIKE '%' OR 1=1 --")
    end

    it "searches by user email" do
      sql = described_class.search_query("test@example.com").to_sql

      expect(sql).to include("ILIKE '%test@example.com%'")
    end
  end
end
