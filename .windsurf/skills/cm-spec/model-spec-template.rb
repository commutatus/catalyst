require 'rails_helper'

RSpec.describe ModelName, type: :model do
  describe 'associations' do
    it { is_expected.to belong_to(:user) }
  end

  describe 'validations' do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:user_id) }
  end

  describe 'enums' do
    it { is_expected.to define_enum_for(:status).with_values(pending: 0, approved: 1, rejected: 2) }
  end

  describe '#custom_method' do
    let(:model_name) { FactoryBot.create(:model_name) }

    it 'returns expected value' do
      expect(model_name.custom_method).to eq(true)
    end
  end

  describe 'scopes' do
    let!(:active_record) { FactoryBot.create(:model_name, is_active: true) }
    let!(:inactive_record) { FactoryBot.create(:model_name, is_active: false) }

    describe '.active' do
      it 'returns only active records' do
        expect(ModelName.active).to include(active_record)
        expect(ModelName.active).not_to include(inactive_record)
      end
    end
  end
end
