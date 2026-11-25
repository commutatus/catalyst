require "rails_helper"

RSpec.describe Catalyst::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers
  include ActionDispatch::TestProcess

  let(:default_params) { {use_route: "catalyst/demo_forms"} }
  let(:user) { FactoryBot.create(:admin_user) }

  before do
    allow_any_instance_of(Catalyst::Role).to receive(:update_trackable_column)
    sign_in user
  end

  def uploaded_file(path, content_type: "text/plain")
    Rack::Test::UploadedFile.new(Rails.root.join(path).to_s, content_type)
  end

  def current_draft
    Catalyst::FormDraft.for_owner(user).order(:created_at).last
  end

  describe "staging attachments on a progressive step" do
    it "stages the uploaded file on the draft record" do
      expect do
        post :create, params: merge_params(
          step: 0,
          demo_form: {name: "Test Form", age: 30, image: uploaded_file("spec/support/fixtures/download.txt")}
        )
      end.to change(ActiveStorage::Blob, :count).by(1)

      draft = current_draft
      expect(draft).to be_present
      expect(draft.staged_attachments["image"]).to be_present
      expect(draft.files.blobs.map(&:id)).to include(draft.staged_attachments["image"])
    end

    it "stages multiple files for a has_many attachment field" do
      post :create, params: merge_params(
        step: 0,
        demo_form: {
          name: "Test Form", age: 30,
          documents: [
            uploaded_file("spec/support/fixtures/download.txt"),
            uploaded_file("spec/support/fixtures/sample.pdf", content_type: "application/pdf")
          ]
        }
      )

      expect(current_draft.staged_attachments["documents"].length).to eq(2)
    end

    it "restores the staged file on the next step render without writing to the record" do
      post :create, params: merge_params(
        step: 0,
        demo_form: {name: "Test Form", age: 30, image: uploaded_file("spec/support/fixtures/download.txt")}
      )
      staged_blob_id = current_draft.staged_attachments["image"]

      post :create, params: merge_params(
        step: 1,
        demo_form: {name: "Test Form", age: 30}
      )

      expect(response).to have_http_status(:ok)
      expect(assigns(:ar_object).image.attached?).to be(true)
      expect(assigns(:ar_object).image.blob_id).to eq(staged_blob_id)
    end
  end

  describe "submitting the final step" do
    it "saves the staged file with the record and clears the draft" do
      post :create, params: merge_params(
        step: 0,
        demo_form: {name: "Test Form", age: 30, image: uploaded_file("spec/support/fixtures/download.txt")}
      )
      staged_blob_id = current_draft.staged_attachments["image"]

      post :create, params: merge_params(
        step: 7,
        demo_form: {name: "Test Form", age: 30, user_id: user.id}
      )

      demo_form = DemoForm.last
      expect(demo_form.name).to eq("Test Form")
      expect(demo_form.image.attached?).to be(true)
      expect(demo_form.image.blob_id).to eq(staged_blob_id)
      expect(current_draft).to be_nil
      expect(ActiveStorage::Blob.exists?(staged_blob_id)).to be(true)
    end

    it "replaces a staged file when a new one is uploaded and purges the old blob" do
      post :create, params: merge_params(
        step: 0,
        demo_form: {name: "Test Form", age: 30, image: uploaded_file("spec/support/fixtures/download.txt")}
      )
      old_blob_id = current_draft.staged_attachments["image"]

      post :create, params: merge_params(
        step: 7,
        demo_form: {
          name: "Test Form", age: 30, user_id: user.id,
          image: uploaded_file("spec/support/fixtures/kira.jpeg", content_type: "image/jpeg")
        }
      )

      demo_form = DemoForm.last
      expect(demo_form.image.attached?).to be(true)
      expect(demo_form.image.blob_id).not_to eq(old_blob_id)
      expect(ActiveStorage::Blob.find_by(id: old_blob_id)).to be_nil
      expect(current_draft).to be_nil
    end
  end

  describe "removing a saved attachment during progressive edit" do
    let(:demo_form) { FactoryBot.create(:demo_form, :with_documents) }

    it "persists the removal mark on the draft when moving to the next step" do
      attachment = demo_form.documents.attachments.first

      patch :update, params: merge_params(
        id: demo_form.id, step: 3,
        attachment_destroy_ids: [attachment.id],
        demo_form: {}
      )

      expect(response).to have_http_status(:ok)
      expect(current_draft.data_hash["_cm_attachment_destroy_ids"]).to include(attachment.id.to_s)
    end

    it "destroys the attachment on the final submit even when marked on an earlier step" do
      attachment = demo_form.documents.attachments.first

      patch :update, params: merge_params(
        id: demo_form.id, step: 3,
        attachment_destroy_ids: [attachment.id],
        demo_form: {}
      )

      patch :update, params: merge_params(
        id: demo_form.id, step: 7,
        demo_form: {name: "New Name", age: 30, user_id: user.id}
      )

      expect(response).to have_http_status(:found)
      expect(ActiveStorage::Attachment.exists?(attachment.id)).to be(false)
      expect(demo_form.documents.attachments.reload.count).to eq(1)
    end
  end
end
