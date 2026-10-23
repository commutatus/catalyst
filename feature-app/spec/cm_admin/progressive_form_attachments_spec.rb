require 'rails_helper'

RSpec.describe CmAdmin::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers
  include ActionDispatch::TestProcess

  let(:default_params) { { use_route: 'cm_admin/demo_forms' } }
  let(:user) { FactoryBot.create(:admin_user) }

  before do
    allow_any_instance_of(CmRole).to receive(:update_trackable_column)
    sign_in user
  end

  def uploaded_file(path, content_type: 'text/plain')
    # Rack::Test::UploadedFile triggers multipart encoding in controller specs;
    # the controller then receives an ActionDispatch::Http::UploadedFile.
    Rack::Test::UploadedFile.new(Rails.root.join(path).to_s, content_type)
  end

  # Direct controller posts carry no form_id, so the draft falls back to the
  # user's current draft (one draft per user).
  def current_draft
    CtFormDraft.for_owner(user).order(:created_at).last
  end

  describe 'staging attachments on a progressive step' do
    it 'stages the uploaded file on the draft record' do
      expect do
        post :create, params: merge_params(
          step: 0,
          demo_form: { name: 'Test Form', age: 30, image: uploaded_file('spec/support/fixtures/download.txt') }
        )
      end.to change(ActiveStorage::Blob, :count).by(1)

      draft = current_draft
      expect(draft).to be_present
      expect(draft.staged_attachments['image']).to be_present
      expect(draft.files.blobs.map(&:id)).to include(draft.staged_attachments['image'])
    end

    it 'stages multiple files for a has_many attachment field' do
      post :create, params: merge_params(
        step: 0,
        demo_form: {
          name: 'Test Form', age: 30,
          documents: [
            uploaded_file('spec/support/fixtures/download.txt'),
            uploaded_file('spec/support/fixtures/sample.pdf', content_type: 'application/pdf')
          ]
        }
      )

      expect(current_draft.staged_attachments['documents'].length).to eq(2)
    end

    it 'restores the staged file on the next step render without writing to the record' do
      post :create, params: merge_params(
        step: 0,
        demo_form: { name: 'Test Form', age: 30, image: uploaded_file('spec/support/fixtures/download.txt') }
      )
      staged_blob_id = current_draft.staged_attachments['image']

      post :create, params: merge_params(
        step: 1,
        demo_form: { name: 'Test Form', age: 30 }
      )

      expect(response).to have_http_status(:ok)
      expect(assigns(:ar_object).image.attached?).to be(true)
      expect(assigns(:ar_object).image.blob_id).to eq(staged_blob_id)
    end
  end

  describe 'submitting the final step' do
    it 'saves the staged file with the record and clears the draft' do
      post :create, params: merge_params(
        step: 0,
        demo_form: { name: 'Test Form', age: 30, image: uploaded_file('spec/support/fixtures/download.txt') }
      )
      staged_blob_id = current_draft.staged_attachments['image']

      post :create, params: merge_params(
        step: 6,
        demo_form: { name: 'Test Form', age: 30, user_id: user.id }
      )

      demo_form = DemoForm.last
      expect(demo_form.name).to eq('Test Form')
      expect(demo_form.image.attached?).to be(true)
      expect(demo_form.image.blob_id).to eq(staged_blob_id)
      expect(current_draft).to be_nil
      expect(ActiveStorage::Blob.exists?(staged_blob_id)).to be(true)
    end

    it 'replaces a staged file when a new one is uploaded and purges the old blob' do
      post :create, params: merge_params(
        step: 0,
        demo_form: { name: 'Test Form', age: 30, image: uploaded_file('spec/support/fixtures/download.txt') }
      )
      old_blob_id = current_draft.staged_attachments['image']

      post :create, params: merge_params(
        step: 6,
        demo_form: {
          name: 'Test Form', age: 30, user_id: user.id,
          image: uploaded_file('spec/support/fixtures/kira.jpeg', content_type: 'image/jpeg')
        }
      )

      demo_form = DemoForm.last
      expect(demo_form.image.attached?).to be(true)
      expect(demo_form.image.blob_id).not_to eq(old_blob_id)
      expect(ActiveStorage::Blob.find_by(id: old_blob_id)).to be_nil
      expect(current_draft).to be_nil
    end
  end
end
