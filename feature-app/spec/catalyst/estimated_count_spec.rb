require "rails_helper"

RSpec.describe "Estimated pagination count" do
  describe Catalyst::ViewHelpers do
    let(:helper) { Class.new { include Catalyst::ViewHelpers }.new }

    describe "#humanized_ar_collection_count" do
      it "renders the exact count without a suffix" do
        expect(helper.humanized_ar_collection_count(10, "Demo Form")).to eq("10 demo forms found")
      end

      it "singularizes for a count of one" do
        expect(helper.humanized_ar_collection_count(1, "Demo Form")).to eq("1 demo form found")
      end

      it "suffixes an estimated count with +" do
        expect(helper.humanized_ar_collection_count(50_000, "Demo Form", estimated: true))
          .to eq("50,000+ demo forms found")
      end

      it "singularizes an estimated count of one" do
        expect(helper.humanized_ar_collection_count(1, "Demo Form", estimated: true))
          .to eq("1+ demo form found")
      end
    end
  end

  describe Catalyst::RecordRelation do
    let(:connection) { double("connection") }
    let(:relation) do
      double("relation").extend(Catalyst::RecordRelation).tap do |rel|
        allow(rel).to receive(:connection).and_return(connection)
        allow(rel).to receive(:klass).and_return(DemoForm)
        allow(rel).to receive(:unscope).and_return(rel)
        allow(rel).to receive(:to_sql).and_return("SELECT demo_forms.* FROM demo_forms")
      end
    end

    describe "#fast_count" do
      it "returns an integer estimate for a real relation and its model class" do
        expect(DemoForm.where(id: 0).fast_count).to be_a(Integer)
        expect(DemoForm.fast_count).to be_a(Integer)
      end

      it "estimates distinct and grouped relations" do
        expect(DemoForm.distinct.select(:id).fast_count).to be_a(Integer)
        expect(DemoForm.select(:id).group(:id).fast_count).to be_a(Integer)
      end

      it "leaves the surrounding transaction usable when EXPLAIN fails" do
        DemoForm.transaction do
          expect(DemoForm.where("no_such_column = 1").fast_count).to be_nil
          expect { DemoForm.count }.not_to raise_error
        end
      end

      it "returns the EXPLAIN estimate, however small" do
        allow(connection).to receive(:select_value).with(/EXPLAIN/).and_return(
          '[{"Plan": {"Plan Rows": 100}}]'
        )

        expect(relation.fast_count).to eq(100)
      end

      it "returns nil when EXPLAIN fails, as it does on non-Postgres databases" do
        allow(connection).to receive(:select_value).with(/EXPLAIN/).and_raise(ActiveRecord::StatementInvalid)

        expect(relation.fast_count).to be_nil
      end

      it "returns nil when the plan cannot be parsed" do
        allow(connection).to receive(:select_value).with(/EXPLAIN/).and_return("not json")

        expect(relation.fast_count).to be_nil
      end

      it "returns nil when the plan has no row estimate" do
        allow(connection).to receive(:select_value).with(/EXPLAIN/).and_return('{"query_block": {}}')

        expect(relation.fast_count).to be_nil
      end
    end
  end

  describe Catalyst::Models::Views::Base do
    let(:view) { described_class.new(name: "demo_forms", source: -> { DemoForm.all }) }
    let(:load_pagy) { -> { view.load(params: {}).pagy } }

    before do
      allow(Catalyst.config).to receive(:count_threshold).and_return(50_000)
      FactoryBot.create(:demo_form)
    end

    it "pages by the estimate when it meets the threshold" do
      allow_any_instance_of(ActiveRecord::Relation).to receive(:fast_count).and_return(60_000)

      expect(load_pagy.call).to have_attributes(count: 60_000, vars: include(estimated_count: true))
    end

    it "counts exactly when the estimate is below the threshold" do
      allow_any_instance_of(ActiveRecord::Relation).to receive(:fast_count).and_return(100)

      pagy = load_pagy.call

      expect(pagy.count).to eq(1)
      expect(pagy.vars).not_to include(:estimated_count)
    end

    it "counts exactly when there is no estimate" do
      allow_any_instance_of(ActiveRecord::Relation).to receive(:fast_count).and_return(nil)

      expect(load_pagy.call.count).to eq(1)
    end

    it "skips fast_count when the threshold is disabled" do
      allow(Catalyst.config).to receive(:count_threshold).and_return(nil)
      expect_any_instance_of(ActiveRecord::Relation).not_to receive(:fast_count)

      expect(load_pagy.call.count).to eq(1)
    end
  end
end
