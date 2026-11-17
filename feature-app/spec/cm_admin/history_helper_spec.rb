require "rails_helper"

RSpec.describe "History page helpers" do
  let(:helper) { Class.new { include CmAdmin::ApplicationHelper }.new }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:record) { FactoryBot.create(:demo_form, user:) }
  let!(:versions) do
    PaperTrail.request.whodunnit = user.id
    3.times { |i| record.update!(name: "Name #{i}") }
    record.versions.reorder("created_at DESC").to_a
  end

  after { PaperTrail.request.whodunnit = nil }

  describe "#history_whodunnit_users" do
    it "loads every version author in one query" do
      users = nil
      queries = count_queries { users = helper.history_whodunnit_users(versions) }

      expect(queries.size).to eq(1)
      expect(users[user.id]).to eq(user)
    end
  end

  describe "#preload_history_items" do
    it "preloads version items so iteration issues no queries" do
      helper.preload_history_items(versions)

      queries = count_queries { versions.each(&:item) }
      expect(queries).to be_empty
    end
  end
end
