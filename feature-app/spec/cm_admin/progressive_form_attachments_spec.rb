require 'rails_helper'

RSpec.describe CmAdmin::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers
  include ActionDispatch::TestProcess

  let(:default_params) { { use_route: 'cm_admin/demo_forms' } }
  let(:user) { FactoryBot.create(:admin_user) }
  let(:draft_context) { { owner: user, ar_model_name: 'DemoForm', ar_action_name: 'new', record_id: 'new' } }

  before do
    allow_any_instance_of(CmRole).to receive(:update_trackable_column)
    sign_in user
  end

  def uploaded_file(path, content_type: 'text/plain')
    # Rack::Test::UploadedFile triggers multipart encoding in controller specs;
    # the controller then receives an ActionDispatch::Http::UploadedFile.
    Rack::Test::UploadedFile.new(Rails.root.join(path).to_s, content_type)
  end

  # ActionController::TestCase rebuilds each request from the previous env
  # (scrub_env!) without clearing CONTENT_TYPE, so a GET that follows a
  # multipart upload POST would parse an empty multipart body. Clear it.
  def clear_upload_content_type
    @request.set_header('CONTENT_TYPE', nil)
  end

  describe 'staging attachments on a progressive step' do
    it 'stages the uploaded file on the draft record' do
      expect do
        post :create, params: merge_params(
          step: 0, commit_action: 'submit',
          demo_form: { name: 'Test Form', age: 30, image: uploaded_file('spec/support/fixtures/download.txt') }
        )
      end.to change(ActiveStorage::Blob, :count).by(1)

      draft = CtFormDraft.find_by(draft_context)
      expect(draft).to be_present
      expect(draft.staged_attachments['image']).to be_present
      expect(draft.files.blobs.map(&:id)).to include(draft.staged_attachments['image'])
    end

    it 'stages multiple files for a has_many attachment field' do
      post :create, params: merge_params(
        step: 0, commit_action: 'submit',
        demo_form: {
          name: 'Test Form', age: 30,
          documents: [
            uploaded_file('spec/support/fixtures/download.txt'),
            uploaded_file('spec/support/fixtures/sample.pdf', content_type: 'application/pdf')
          ]
        }
      )

      draft = CtFormDraft.find_by(draft_context)
      expect(draft.staged_attachments['documents'].length).to eq(2)
    end

    it 'restores the staged file on the next step render without writing to the record' do
      post :create, params: merge_params(
        step: 0, commit_action: 'submit',
        demo_form: { name: 'Test Form', age: 30, image: uploaded_file('spec/support/fixtures/download.txt') }
      )
      staged_blob_id = CtFormDraft.find_by(draft_context).staged_attachments['image']

      clear_upload_content_type
      get :new, params: default_params
      expect(response).to have_http_status(:ok)
      expect(assigns(:ar_object).image.attached?).to be(true)
      expect(assigns(:ar_object).image.blob_id).to eq(staged_blob_id)
    end
  end

  describe 'submitting the final step' do
    it 'saves the staged file with the record and clears the draft' do
      post :create, params: merge_params(
        step: 0, commit_action: 'submit',
        demo_form: { name: 'Test Form', age: 30, image: uploaded_file('spec/support/fixtures/download.txt') }
      )
      staged_blob_id = CtFormDraft.find_by(draft_context).staged_attachments['image']

      post :create, params: merge_params(
        step: 6, commit_action: 'submit',
        demo_form: { name: 'Test Form', age: 30, user_id: user.id }
      )

      demo_form = DemoForm.last
      expect(demo_form.name).to eq('Test Form')
      expect(demo_form.image.attached?).to be(true)
      expect(demo_form.image.blob_id).to eq(staged_blob_id)
      expect(CtFormDraft.find_by(draft_context)).to be_nil
      expect(ActiveStorage::Blob.exists?(staged_blob_id)).to be(true)
    end

    it 'replaces a staged file when a new one is uploaded and purges the old blob' do
      post :create, params: merge_params(
        step: 0, commit_action: 'submit',
        demo_form: { name: 'Test Form', age: 30, image: uploaded_file('spec/support/fixtures/download.txt') }
      )
      old_blob_id = CtFormDraft.find_by(draft_context).staged_attachments['image']

      post :create, params: merge_params(
        step: 6, commit_action: 'submit',
        demo_form: {
          name: 'Test Form', age: 30, user_id: user.id,
          image: uploaded_file('spec/support/fixtures/kira.jpeg', content_type: 'image/jpeg')
        }
      )

      demo_form = DemoForm.last
      expect(demo_form.image.attached?).to be(true)
      expect(demo_form.image.blob_id).not_to eq(old_blob_id)
      expect(ActiveStorage::Blob.find_by(id: old_blob_id)).to be_nil
      expect(CtFormDraft.find_by(draft_context)).to be_nil
    end
  end

  describe 'discarding a draft' do
    it 'purges the staged files and destroys the draft' do
      post :create, params: merge_params(
        step: 0, commit_action: 'submit',
        demo_form: { name: 'Test Form', age: 30, image: uploaded_file('spec/support/fixtures/download.txt') }
      )
      staged_blob_id = CtFormDraft.find_by(draft_context).staged_attachments['image']

      delete :clear_progressive_form, params: merge_params(model_name: 'demo_form', action_name: 'new')

      expect(response).to have_http_status(:ok)
      expect(CtFormDraft.find_by(draft_context)).to be_nil
      expect(ActiveStorage::Blob.find_by(id: staged_blob_id)).to be_nil
    end
  end

  describe 'edit flow' do
    let!(:demo_form) { FactoryBot.create(:demo_form, user:) }
    let(:edit_draft_context) { { owner: user, ar_model_name: 'DemoForm', ar_action_name: 'edit', record_id: demo_form.id.to_s } }

    it 'previews the staged file on GET without persisting attachment changes' do
      post :update, params: merge_params(
        id: demo_form.id, step: 0, commit_action: 'submit',
        demo_form: { image: uploaded_file('spec/support/fixtures/kira.jpeg', content_type: 'image/jpeg') }
      )
      staged_blob_id = CtFormDraft.find_by(edit_draft_context).staged_attachments['image']

      clear_upload_content_type
      get :edit, params: merge_params(id: demo_form.id)
      expect(assigns(:ar_object).image.attached?).to be(true)
      expect(assigns(:ar_object).image.blob_id).to eq(staged_blob_id)
      expect(demo_form.reload.image.attached?).to be(false)
    end

    it 'persists the staged file on the final update and clears the draft' do
      post :update, params: merge_params(
        id: demo_form.id, step: 0, commit_action: 'submit',
        demo_form: { image: uploaded_file('spec/support/fixtures/kira.jpeg', content_type: 'image/jpeg') }
      )
      staged_blob_id = CtFormDraft.find_by(edit_draft_context).staged_attachments['image']

      patch :update, params: merge_params(
        id: demo_form.id, step: 6, commit_action: 'submit',
        demo_form: { name: 'Updated Name', user_id: user.id }
      )

      expect(demo_form.reload.name).to eq('Updated Name')
      expect(demo_form.image.attached?).to be(true)
      expect(demo_form.image.blob_id).to eq(staged_blob_id)
      expect(CtFormDraft.find_by(edit_draft_context)).to be_nil
    end
  end

  describe 'draft size' do
    it 'stores large drafts in the database instead of the session cookie' do
      post :save_progressive_form, params: merge_params(
        step: 0, model_name: 'demo_form', action_name: 'new',
        demo_form: { name: 'Huge Draft', description: 'x' * 10_000 }
      )

      expect(response).to have_http_status(:ok)
      draft = CtFormDraft.find_by(draft_context)
      expect(draft.data['description'].length).to eq(10_000)
      expect(draft.data['saved_at']).to be_nil
      expect(draft.saved_at).to be_present
    end
  end
end
