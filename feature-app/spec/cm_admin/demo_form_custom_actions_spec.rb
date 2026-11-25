require "rails_helper"

RSpec.describe "DemoForm custom actions", type: :request do
  let(:user) { cm_admin_sign_in }
  let(:turbo_stream) { {"Accept" => "text/vnd.turbo-stream.html"} }
  let!(:demo_form) { FactoryBot.create(:demo_form, :draft, name: "Draft Form", age: 25, user:) }

  def approve(headers = {})
    patch cm_admin_path(DemoForm, :approve, demo_form), headers:
  end

  describe "approve" do
    it "publishes the form" do
      expect(cm_admin_run(demo_form, :approve)).to succeed
      expect(demo_form.reload.status).to eq("published")
    end

    it "redirects turbo stream requests with see other" do
      approve(turbo_stream)

      expect(response).to have_http_status(:see_other)
      expect(response.location).to include("/cm_admin/demo_forms/#{demo_form.id}")
      expect(demo_form.reload.status).to eq("published")
    end

    context "when the code block returns a record with errors" do
      before do
        allow_any_instance_of(DemoForm).to receive(:update!) { |form| form.errors.add(:base, "cannot be approved") }
      end

      it "fails with the record's errors" do
        expect(cm_admin_run(demo_form, :approve)).to fail_with("cannot be approved")
      end

      it "renders the error alert in the modal via turbo stream" do
        approve(turbo_stream)

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include("targets=\"[data-modal-alerts-for=&#39;approve&#39;]\"")
        expect(response.body).to include("Approve was unsuccessful")
        expect(response.body).to include("fa-solid fa-circle-xmark")
        expect(response.body).to include("cannot be approved")
      end

      it "redirects HTML requests back with a flash alert" do
        approve("Referer" => "/cm_admin/demo_forms")

        expect(response).to redirect_to("/cm_admin/demo_forms#row-#{demo_form.id}")
        expect(flash[:alert]).to include("cannot be approved")
      end
    end

    context "when the code block raises" do
      before do
        allow_any_instance_of(DemoForm).to receive(:update!).and_raise("approval exploded")
      end

      it "fails with the exception's message" do
        expect(cm_admin_run(demo_form, :approve)).to fail_with("approval exploded")
      end

      it "renders the error alert in the modal via turbo stream" do
        approve(turbo_stream)

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include("targets=\"[data-modal-alerts-for=&#39;approve&#39;]\"")
        expect(response.body).to include("approval exploded")
      end
    end
  end

  describe "PATCH #bulk_upload_media" do
    let(:blob) do
      ActiveStorage::Blob.create_and_upload!(
        io: File.open(Rails.root.join("spec/support/fixtures/Image1.jpg")),
        filename: "cirque.jpg",
        content_type: "image/jpeg"
      )
    end

    let(:png_blob) do
      ActiveStorage::Blob.create_and_upload!(
        io: File.open(Rails.root.join("spec/support/fixtures/Image3.png")),
        filename: "mountains.png",
        content_type: "image/png"
      )
    end

    it "creates a sub form record for each uploaded media file" do
      expect do
        patch :bulk_upload_media,
          params: default_params.merge(id: demo_form.id,
            demo_form: {attachments: [blob.signed_id, png_blob.signed_id]}),
          format: :turbo_stream
      end.to change { demo_form.sub_forms.reload.count }.by(2)

      expect(response).to have_http_status(:see_other)
      expect(demo_form.sub_forms.pluck(:name)).to match_array(%w[cirque.jpg mountains.png])
      expect(demo_form.sub_forms.map { |sub_form| sub_form.attachment.attached? }).to all(be(true))
    end

    it "keeps previously uploaded media items" do
      FactoryBot.create(:sub_form, :with_attachment, demo_form:, name: "existing.jpg")

      expect do
        patch :bulk_upload_media,
          params: default_params.merge(id: demo_form.id, demo_form: {attachments: [blob.signed_id]}),
          format: :turbo_stream
      end.to change { demo_form.sub_forms.reload.count }.from(1).to(2)
    end

    context "when a file fails to attach partway through" do
      it "rolls back the media records created earlier in the loop" do
        expect do
          patch :bulk_upload_media,
            params: default_params.merge(id: demo_form.id,
              demo_form: {attachments: [blob.signed_id, "invalid-signed-id"]}),
            format: :turbo_stream
        end.not_to change(SubForm, :count)

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end
end
