require 'rails_helper'

RSpec.describe CtFormDraft, type: :model do
  describe 'validations' do
    it 'requires a form_id' do
      draft = FactoryBot.build(:ct_form_draft, form_id: nil)
      expect(draft).not_to be_valid
      expect(draft.errors[:form_id]).to be_present
    end

    it 'enforces a unique form_id' do
      FactoryBot.create(:ct_form_draft, form_id: 'abc-123')
      expect { FactoryBot.create(:ct_form_draft, form_id: 'abc-123') }.to raise_error(ActiveRecord::RecordInvalid)
    end
  end

  describe '#data_hash' do
    it 'returns an empty hash when data is nil' do
      draft = FactoryBot.build(:ct_form_draft, data: nil)
      expect(draft.data_hash).to eq({})
    end
  end

  describe 'file staging' do
    def uploaded_file(path)
      ActionDispatch::Http::UploadedFile.new(
        tempfile: File.open(Rails.root.join(path)),
        filename: File.basename(path),
        type: 'text/plain'
      )
    end

    it 'stages uploaded files and restores them onto a record' do
      draft = FactoryBot.create(:ct_form_draft)
      file = uploaded_file('spec/support/fixtures/download.txt')

      draft.stage_files!('image' => file)
      draft.save!
      expect(draft.staged_attachments['image']).to be_present

      record = DemoForm.new
      draft.restore_attachments(record)
      expect(record.image.attached?).to be(true)
    end

    it 'purges staged blobs on purge_and_destroy' do
      draft = FactoryBot.create(:ct_form_draft)
      file = uploaded_file('spec/support/fixtures/download.txt')
      draft.stage_files!('image' => file)
      draft.save!
      blob_id = draft.staged_attachments['image']

      draft.purge_and_destroy

      expect(ActiveStorage::Blob.find_by(id: blob_id)).to be_nil
      expect(CtFormDraft.exists?(draft.id)).to be(false)
    end
  end
end
