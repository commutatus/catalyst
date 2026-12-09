require "rails_helper"

RSpec.describe Catalyst::BulkActionProcessor do
  let(:user) { FactoryBot.create(:admin_user) }
  let(:index_field) { double("index_field", field_name: :name) }
  let(:model) { double("model", ar_model: DemoForm, available_fields: {index: [index_field]}) }
  let(:code_block) { ->(_id) {} }
  let(:action) { double("action", code_block:) }
  let(:params) { {selected_ids: demo_forms.map(&:id).join(",")} }
  let(:processor) { described_class.new(action, model, params) }

  let!(:demo_forms) do
    [
      FactoryBot.create(:demo_form, name: "Alpha", user:),
      FactoryBot.create(:demo_form, name: "Bravo", user:)
    ]
  end

  describe "#perform_individual_action" do
    context "when all records succeed" do
      it "collects a success record for each selected id" do
        processor.perform_individual_action

        expect(processor.success_records.map(&:row_identifier)).to eq(%w[Alpha Bravo])
        expect(processor.invalid_records).to be_empty
      end
    end

    context "when a record fails with a generic error" do
      let(:code_block) { ->(id) { raise "something went wrong" if DemoForm.find(id).name == "Alpha" } }

      it "marks only the failing record as invalid" do
        processor.perform_individual_action

        expect(processor.success_records.map(&:row_identifier)).to eq(%w[Bravo])
        expect(processor.invalid_records.size).to eq(1)
        expect(processor.invalid_records.first.formatted_error_message).to eq("Alpha - something went wrong")
      end
    end

    context "when a record fails with ActiveRecord::RecordInvalid" do
      let(:code_block) do
        lambda do |id|
          record = DemoForm.find(id)
          record.update!(name: nil) if record.name == "Alpha"
        end
      end

      it "prefixes the record identifier to the validation messages" do
        processor.perform_individual_action

        expect(processor.invalid_records.first.formatted_error_message).to eq("Alpha - Name can&#39;t be blank")
      end
    end

    context "when validation messages contain HTML" do
      let(:code_block) do
        lambda do |id|
          record = DemoForm.find(id)
          record.errors.add(:base, "<img src=x onerror=alert(1)>")
          raise ActiveRecord::RecordInvalid, record
        end
      end

      it "escapes validation text in the formatted message" do
        processor.perform_individual_action

        expect(processor.invalid_records.first.formatted_error_message).to eq("Alpha - &lt;img src=x onerror=alert(1)&gt;")
      end
    end

    context "when a record fails with NoMethodError" do
      let(:code_block) { ->(id) { nil.undefined_call if DemoForm.find(id).name == "Alpha" } }

      it "truncates the receiver portion of the exception message" do
        processor.perform_individual_action

        expect(processor.invalid_records.first.formatted_error_message).to start_with("Alpha - undefined method")
      end
    end

    context "when the exception contains HTML" do
      let(:code_block) { ->(_id) { raise "<img src=x onerror=alert(1)>" } }

      it "escapes exception text in the formatted message" do
        processor.perform_individual_action

        expect(processor.invalid_records.first.formatted_error_message).to eq("Alpha - &lt;img src=x onerror=alert(1)&gt;")
      end
    end

    context "when the record identifier contains HTML" do
      let!(:demo_forms) do
        [FactoryBot.create(:demo_form, name: "<img src=x onerror=alert(1)>", user:)]
      end
      let(:code_block) { ->(_id) { raise "boom" } }

      it "escapes the identifier in the formatted error message" do
        processor.perform_individual_action

        message = processor.invalid_records.first.formatted_error_message
        expect(message).to include("&lt;img src=x onerror=alert(1)&gt;")
        expect(message).not_to include("<img")
      end
    end
  end

  describe "#perform_bulk_action" do
    let(:code_block) { ->(_ids) { raise StandardError, "bulk exploded" } }

    context "when the exception contains HTML" do
      let(:code_block) { ->(_ids) { raise "<img src=x onerror=alert(1)>" } }

      it "escapes exception text in the formatted message" do
        processor.perform_bulk_action

        expect(processor.invalid_records.first.formatted_error_message).to eq("&lt;img src=x onerror=alert(1)&gt;")
      end
    end

    it "records a single failure wrapping all selected ids" do
      processor.perform_bulk_action

      expect(processor.invalid_records.size).to eq(1)
      record = processor.invalid_records.first
      expect(record.failed_id).to eq(demo_forms.map { |form| form.id.to_s })
      expect(record.formatted_error_message).to eq("bulk exploded")
    end
  end
end
