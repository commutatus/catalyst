require "rails_helper"

RSpec.describe "Association column search filter" do
  describe CmAdmin::Models::Filter do
    it "matches records through a belongs_to association without DISTINCT" do
      user = FactoryBot.create(:user, email: "needle@example.com")
      match = FactoryBot.create(:demo_form, user:)
      FactoryBot.create(:demo_form, user: FactoryBot.create(:user, email: "hay@example.com"))

      filter = described_class.new(db_column_name: [:name, {user: [:email]}], filter_type: :search)
      records = described_class.cm_search_filter("needle", DemoForm.all, [filter])

      expect(records.to_sql).not_to match(/distinct/i)
      expect(records).to contain_exactly(match)
    end

    it "keeps one row per record when a has_many join multiplies rows" do
      job = FactoryBot.create(:job, title: "Other title")
      FactoryBot.create(:job_question, job:, question: "Needle one")
      FactoryBot.create(:job_question, job:, question: "Needle two")

      filter = described_class.new(db_column_name: [{job_questions: [:question]}], filter_type: :search)
      records = described_class.cm_search_filter("Needle", Job.all, [filter])

      expect(records.to_sql).not_to match(/distinct/i)
      expect(records.to_a).to eq([job])
    end

    it "still matches a record with no associated row when its own column matches" do
      match = FactoryBot.create(:job, title: "Needle title")
      job_with_question = FactoryBot.create(:job, title: "Other title")
      FactoryBot.create(:job_question, job: job_with_question, question: "Unrelated question")

      filter = described_class.new(db_column_name: [:title, {job_questions: [:question]}], filter_type: :search)
      records = described_class.cm_search_filter("needle", Job.all, [filter])

      expect(records).to contain_exactly(match)
    end

    it "keeps the matched-id subquery to one column when sorts already selected columns" do
      user = FactoryBot.create(:user, email: "needle@example.com")
      match = FactoryBot.create(:demo_form, user:, name: "Needle form")

      filter = described_class.new(db_column_name: [:name, {user: [:email]}], filter_type: :search)
      pre_sorted = DemoForm.left_joins(:user).select(:id, :name).order("demo_forms.name")
      records = described_class.cm_search_filter("needle", pre_sorted, [filter])

      expect(records.map(&:id)).to contain_exactly(match.id)
    end
  end
end
