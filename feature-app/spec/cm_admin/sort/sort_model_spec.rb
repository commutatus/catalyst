require 'rails_helper'

RSpec.describe CmAdmin::Models::Sort do
  describe '#initialize' do
    it 'normalizes the column and applies defaults' do
      sort = described_class.new(column: :created_at)

      expect(sort.column).to eq('created_at')
      # Display names are derived with String#titleize.
      expect(sort.display_name).to eq('Created At')
      expect(sort).to be_visible(nil)
      expect(sort).not_to be_configured_as_default
    end

    it 'applies configured options' do
      condition = lambda(&:present?)
      sort = described_class.new(
        column: :updated_at,
        display_name: 'Last Updated',
        default: true,
        default_direction: 'desc',
        display_if: condition
      )

      expect(sort.display_name).to eq('Last Updated')
      expect(sort.default_direction).to eq('desc')
      expect(sort).to be_configured_as_default
      expect(sort).not_to be_visible(nil)
    end
  end

  describe '.apply_sorts' do
    it 'applies configured sorts in parameter order' do
      cm_model = CmAdmin::Model.find_by(name: 'UserForm')
      records = UserForm.all

      sorted_records = described_class.apply_sorts(
        cm_model:,
        records:,
        sort_params: {
          'age' => { 'dir' => 'desc' },
          'created_at' => { 'dir' => 'asc' }
        }
      )

      # UserForm is backed by the demo_forms table (self.table_name = 'demo_forms').
      expect(sorted_records.to_sql).to include(
        "ORDER BY age DESC NULLS FIRST, #{UserForm.table_name}.created_at asc NULLS LAST"
      )
    end

    it 'falls back to the default sort when no requested column is configured' do
      cm_model = CmAdmin::Model.find_by(name: 'UserForm')
      records = UserForm.all

      sorted_records = described_class.apply_sorts(
        cm_model:,
        records:,
        sort_params: { 'unconfigured' => { 'dir' => 'desc' } }
      )
      default_sorted_records = described_class.apply_sorts(cm_model:, records:, sort_params: nil)

      expect(sorted_records.to_sql).to include('ORDER BY')
      expect(sorted_records.to_sql).to eq(default_sorted_records.to_sql)
    end
  end
end
