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

    context "when success_message returns a String" do
      before do
        action = CmAdmin::Model.find_by(name: "DemoForm").find_action(:approve)
        allow(action).to receive_messages(success_message: ->(record) { "#{record.name} was approved" })
      end

      it "uses the String as the alert body" do
        approve("Referer" => "/cm_admin/demo_forms")

        expect(flash[:success]).to include("Draft Form was approved")
      end
    end
  end
end
