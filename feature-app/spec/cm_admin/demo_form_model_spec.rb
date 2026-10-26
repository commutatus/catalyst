require 'rails_helper'

RSpec.describe DemoForm, type: :model do
  let(:user) { FactoryBot.create(:user) }

  describe 'status transitions' do
    it 'cannot be published directly from rejected' do
      demo_form = FactoryBot.create(:demo_form, :rejected, user:)

      demo_form.status = :published

      expect(demo_form).not_to be_valid
      expect(demo_form.errors[:status]).to include('can publish only from draft status')
    end

    it 'cannot be published directly from archived' do
      demo_form = FactoryBot.create(:demo_form, :archived, user:)

      demo_form.status = :published

      expect(demo_form).not_to be_valid
      expect(demo_form.errors[:status]).to include('can publish only from draft status')
    end

    it 'can move from rejected to draft' do
      demo_form = FactoryBot.create(:demo_form, :rejected, user:)

      demo_form.status = :draft

      expect(demo_form).to be_valid
    end

    it 'can be published after moving back to draft' do
      demo_form = FactoryBot.create(:demo_form, :rejected, user:)
      demo_form.update!(status: :draft)

      demo_form.status = :published

      expect(demo_form).to be_valid
    end

    it 'can be published from draft' do
      demo_form = FactoryBot.create(:demo_form, user:)

      demo_form.status = :published

      expect(demo_form).to be_valid
    end

    it 'can be archived from rejected' do
      demo_form = FactoryBot.create(:demo_form, :rejected, user:)

      demo_form.status = :archived

      expect(demo_form).to be_valid
    end

    it 'can move from archived to draft' do
      demo_form = FactoryBot.create(:demo_form, :archived, user:)

      demo_form.status = :draft

      expect(demo_form).to be_valid
    end
  end
end
