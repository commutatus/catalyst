require "rails_helper"

RSpec.describe CmAdmin::Actions::Helpers::Filtering do
  subject(:helper) { Class.new { include CmAdmin::Actions::Helpers::Filtering }.new }

  describe "#preload_lazily" do
    it "marks the relation to batch-load associations on first access" do
      relation = helper.preload_lazily(DemoForm.all)

      expect(relation.send(:preloads_associations_lazily?)).to be true
    end

    it "leaves the given relation untouched so a cached policy scope is not changed" do
      scope = DemoForm.all

      helper.preload_lazily(scope)

      expect(scope.send(:preloads_associations_lazily?)).to be false
    end

    it "returns anything that is not a relation as is" do
      records = [FactoryBot.build_stubbed(:demo_form)]

      expect(helper.preload_lazily(records)).to equal(records)
    end

    it "loads an association for every row with one query" do
      FactoryBot.create_list(:demo_form, 3)
      records = helper.preload_lazily(DemoForm.order(:id).limit(3)).to_a

      user_queries = count_queries { records.each(&:user) }

      expect(user_queries.size).to eq(1)
    end
  end
end
