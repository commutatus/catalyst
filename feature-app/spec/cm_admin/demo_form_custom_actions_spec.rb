require "rails_helper"

RSpec.describe CmAdmin::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  render_views

  let(:default_params) { {use_route: "cm_admin/demo_forms"} }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, :draft, name: "Draft Form", age: 25, user:) }

  before { sign_in user }

  describe "PATCH #approve" do
    it "redirects turbo stream requests with see other" do
      patch :approve, params: default_params.merge(id: demo_form.id), format: :turbo_stream

      expect(response).to have_http_status(:see_other)
      expect(response.location).to include("/cm_admin/demo_forms/#{demo_form.id}")
      expect(demo_form.reload.status).to eq("published")
    end

    context "when the code block returns a record with errors" do
      let(:action_double) do
        record = demo_form.tap { |form| form.errors.add(:base, "cannot be approved") }
        double("action", controller_action_name: "cm_custom_action", action_type: :custom,
          name: "approve", formatted_name: "Approve", display_type: :modal, partial: nil,
          parent: nil, child_records: nil, route_type: "member", model_name: "DemoForm",
          code_block: ->(_arg) { record },
          success_message: ->(_arg) {}, error_message: ->(_arg, _err) {},
          alerts: [], tab_action?: false, alert_type: :flash)
      end

      before do
        allow(CmAdmin::Models::Action).to receive(:find_by).and_return(action_double)
      end

      it "renders the error alert in the modal via turbo stream" do
        patch :approve, params: default_params.merge(id: demo_form.id), format: :turbo_stream

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include("targets=\"[data-modal-alerts-for=&#39;approve&#39;]\"")
        expect(response.body).to include("Approve was unsuccessful")
        expect(response.body).to include("fa-solid fa-circle-xmark")
        expect(response.body).to include("cannot be approved")
      end

      it "redirects HTML requests back with a flash alert" do
        request.env["HTTP_REFERER"] = "/cm_admin/demo_forms"
        patch :approve, params: default_params.merge(id: demo_form.id), format: :html

        expect(response).to redirect_to("/cm_admin/demo_forms#row-#{demo_form.id}")
        expect(flash[:alert]).to include("cannot be approved")
      end
    end

    context "when the code block raises" do
      let(:action_double) do
        double("action", controller_action_name: "cm_custom_action", action_type: :custom,
          name: "approve", formatted_name: "Approve", display_type: :modal, partial: nil,
          parent: nil, child_records: nil, route_type: "member", model_name: "DemoForm",
          code_block: ->(_arg) { raise "approval exploded" },
          success_message: ->(_arg) {}, error_message: ->(_arg, _err) {},
          alerts: [], tab_action?: false)
      end

      before do
        allow(CmAdmin::Models::Action).to receive(:find_by).and_return(action_double)
      end

      it "renders the error alert in the modal via turbo stream" do
        patch :approve, params: default_params.merge(id: demo_form.id), format: :turbo_stream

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
