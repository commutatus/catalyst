require "rails_helper"

RSpec.describe CmAdmin::Models::Sort do
  describe "#initialize" do
    it "normalizes the column and applies defaults" do
      sort = described_class.new(column: :created_at)

      expect(sort.column).to eq("created_at")
      expect(sort.display_name).to eq("Created At")
      expect(sort).to be_visible(nil)
      expect(sort).not_to be_configured_as_default
    end

    it "applies configured options" do
      condition = lambda(&:present?)
      sort = described_class.new(
        column: :updated_at,
        display_name: "Last Updated",
        default: true,
        default_direction: "desc",
        display_if: condition
      )

      expect(sort.display_name).to eq("Last Updated")
      expect(sort.default_direction).to eq("desc")
      expect(sort).to be_configured_as_default
      expect(sort).not_to be_visible(nil)
    end
  end

  describe ".apply_sorts" do
    it "applies configured sorts in parameter order" do
      cm_model = CmAdmin::Model.find_by(name: "UserForm")
      records = UserForm.all

      sorted_records = described_class.apply_sorts(
        cm_model:,
        records:,
        sort_params: {
          "age" => {"dir" => "desc"},
          "created_at" => {"dir" => "asc"}
        }
      )

      expect(sorted_records.to_sql).to include(
        %(ORDER BY age DESC NULLS FIRST, "#{UserForm.table_name}"."created_at" ASC NULLS LAST)
      )
    end

    it "falls back to the default sort when no requested column is configured" do
      cm_model = CmAdmin::Model.find_by(name: "UserForm")
      records = UserForm.all

      sorted_records = described_class.apply_sorts(
        cm_model:,
        records:,
        sort_params: {"unconfigured" => {"dir" => "desc"}}
      )
      default_sorted_records = described_class.apply_sorts(cm_model:, records:, sort_params: nil)

      expect(sorted_records.to_sql).to include("ORDER BY")
      expect(sorted_records.to_sql).to eq(default_sorted_records.to_sql)
    end
  end

  describe ".sort_records for associations" do
    it "orders by a belongs_to column and keeps NULL foreign key rows last" do
      cm_model = CmAdmin::Model.find_by(name: "DemoForm")
      alpha = FactoryBot.create(:demo_form, currency: FactoryBot.create(:constant, name: "Alpha"))
      zeta = FactoryBot.create(:demo_form, currency: FactoryBot.create(:constant, name: "Zeta"))
      no_currency = FactoryBot.create(:demo_form, currency: nil)

      sorted = described_class.sort_records(
        cm_model:, records: DemoForm.where(id: [alpha.id, zeta.id, no_currency.id]),
        sort: described_class.new(column: "currency_name"), direction: "asc"
      ).to_a

      expect(sorted).to eq([alpha, zeta, no_currency])
    end

    it "returns each parent once when ordering by a has_many column" do
      cm_model = CmAdmin::Model.find_by(name: "Job")
      low = FactoryBot.create(:job)
      FactoryBot.create(:job_question, job: low, question: "Apple?")
      FactoryBot.create(:job_question, job: low, question: "Zebra?")
      high = FactoryBot.create(:job)
      FactoryBot.create(:job_question, job: high, question: "Mango?")
      childless = FactoryBot.create(:job)

      sorted = described_class.sort_records(
        cm_model:, records: Job.where(id: [low.id, high.id, childless.id]),
        sort: described_class.new(column: "job_questions_question"), direction: "asc"
      ).to_a

      expect(sorted).to eq([low, high, childless])
    end
  end

  describe ".sort_records for jsonb columns" do
    let(:cm_model) { CmAdmin::Model.find_by(name: "LeaveRequest") }
    let(:user) { FactoryBot.create(:user) }
    let(:leave_type) { FactoryBot.create(:leave_type) }

    before do
      FactoryBot.create(:employee_leave_balance, user:, leave_type:, total_credited: 20)
    end

    it "casts the extracted value, not the key" do
      sorted = described_class.sort_records(
        cm_model:, records: LeaveRequest.all,
        sort: described_class.new(column: "approved_by"), direction: "asc", datatype: "INTEGER"
      )

      expect(sorted.to_sql).to include(
        %(("leave_requests"."status_change_log" ->> 'approved_by') :: INTEGER)
      )
    end

    it "orders by a typed jsonb key" do
      low = FactoryBot.create(:leave_request, user:, leave_type:)
      high = FactoryBot.create(:leave_request, user:, leave_type:, start_date: low.start_date + 7.days)
      unapproved = FactoryBot.create(:leave_request, user:, leave_type:, start_date: low.start_date + 14.days)
      low.update_column(:status_change_log, {"approved_by" => 10})
      high.update_column(:status_change_log, {"approved_by" => 20})

      sorted = described_class.sort_records(
        cm_model:, records: LeaveRequest.where(id: [low.id, high.id, unapproved.id]),
        sort: described_class.new(column: "approved_by"), direction: "asc", datatype: "INTEGER"
      ).to_a

      expect(sorted).to eq([low, high, unapproved])
    end
  end
end
