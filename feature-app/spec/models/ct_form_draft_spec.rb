require 'rails_helper'

RSpec.describe CtFormDraft, type: :model do
  include ActionDispatch::TestProcess

  let(:user) { FactoryBot.create(:user) }
  let(:draft) { FactoryBot.create(:ct_form_draft, owner: user) }

  def uploaded_file(path, content_type: 'text/plain')
    ActionDispatch::Http::UploadedFile.new(
      tempfile: File.open(Rails.root.join(path)),
      filename: File.basename(path),
      type: content_type
    )
  end

  describe '.find_or_initialize_for' do
    it 'scopes drafts per owner and form context' do
      record_scoped = FactoryBot.create(:ct_form_draft, owner: user, ar_action_name: 'edit', record_id: '12')
      draft

      new_draft = CtFormDraft.find_or_initialize_for(user, ar_model_name: 'DemoForm', ar_action_name: 'new')
      edit_draft = CtFormDraft.find_or_initialize_for(user, ar_model_name: 'DemoForm', ar_action_name: 'edit', record_id: '12')

      expect(new_draft).to eq(draft)
      expect(edit_draft).to eq(record_scoped)
    end

    it 'does not create a record on lookup' do
      expect do
        CtFormDraft.find_or_initialize_for(user, ar_model_name: 'DemoForm', ar_action_name: 'new')
      end.not_to change(CtFormDraft, :count)
    end
  end

  describe '#stage_files!' do
    it 'stores the staged blob id keyed by field name' do
      draft.stage_files!('image' => uploaded_file('spec/support/fixtures/download.txt'))
      draft.save!

      expect(draft.staged_attachments['image']).to eq(draft.files.blobs.first.id)
    end

    it 'stages an array of files for a has_many field' do
      draft.stage_files!('documents' => [
                           uploaded_file('spec/support/fixtures/download.txt'),
                           uploaded_file('spec/support/fixtures/sample.pdf', content_type: 'application/pdf')
                         ])
      draft.save!

      expect(draft.staged_attachments['documents'].length).to eq(2)
      expect(draft.files.blobs.count).to eq(2)
    end

    it 'replaces a staged file and purges the previous blob' do
      draft.stage_files!('image' => uploaded_file('spec/support/fixtures/download.txt'))
      draft.save!
      old_blob_id = draft.staged_attachments['image']

      draft.stage_files!('image' => uploaded_file('spec/support/fixtures/kira.jpeg', content_type: 'image/jpeg'))
      draft.save!

      expect(draft.staged_attachments['image']).not_to eq(old_blob_id)
      expect(ActiveStorage::Blob.find_by(id: old_blob_id)).to be_nil
    end
  end

  describe '#restore_attachments' do
    it 'attaches the staged blobs onto the record without saving' do
      draft.stage_files!('image' => uploaded_file('spec/support/fixtures/download.txt'))
      draft.save!

      demo_form = DemoForm.new(name: 'Test', age: 30, user: user)
      draft.restore_attachments(demo_form)

      expect(demo_form.image.attached?).to be(true)
      expect(demo_form.image.blob_id).to eq(draft.staged_attachments['image'])
      expect(demo_form).not_to be_persisted
    end

    it 'restores has_many attachments alongside existing ones' do
      existing = ActiveStorage::Blob.create_and_upload!(io: StringIO.new('existing'), filename: 'existing.txt', content_type: 'text/plain')
      demo_form = DemoForm.create!(name: 'Test', age: 30, user: user, documents: [existing])

      draft.stage_files!('documents' => [uploaded_file('spec/support/fixtures/sample.pdf', content_type: 'application/pdf')])
      draft.save!

      draft.restore_attachments(demo_form)

      expect(demo_form.documents.map(&:blob_id)).to contain_exactly(existing.id, draft.staged_attachments['documents'].first)
    end
  end

  describe '#purge_and_destroy' do
    it 'purges the staged blobs and destroys the draft' do
      draft.stage_files!('image' => uploaded_file('spec/support/fixtures/download.txt'))
      draft.save!
      staged_blob_id = draft.staged_attachments['image']

      draft.purge_and_destroy

      expect(CtFormDraft.exists?(draft.id)).to be(false)
      expect(ActiveStorage::Blob.find_by(id: staged_blob_id)).to be_nil
    end
  end
end
