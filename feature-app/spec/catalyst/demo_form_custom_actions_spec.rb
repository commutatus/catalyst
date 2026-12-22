require "rails_helper"

RSpec.describe "DemoForm custom actions", type: :request do
  let(:user) { catalyst_sign_in }
  let(:turbo_stream) { {"Accept" => "text/vnd.turbo-stream.html"} }
  let!(:demo_form) { FactoryBot.create(:demo_form, :draft, name: "Draft Form", age: 25, user:) }

  describe "top-level action declarations" do
    let(:model) { Catalyst::Model.find_by(name: "DemoForm") }

    it "renders custom groups on show pages and bulk groups in the selection toolbar" do
      get "/catalyst/demo_forms/#{demo_form.id}"
      expect(response).to have_http_status(:ok)
      html = Nokogiri::HTML(response.body)
      expect(html.css(".entity-header__actions .menu-header").map(&:text).join).to include("Workflow")
      expect(html.css(".entity-header__actions").text).not_to include("Export All", "Bulk workflow")

      get "/catalyst/demo_forms"
      expect(response).to have_http_status(:ok)
      html = Nokogiri::HTML(response.body)
      expect(html.css(".entity-header__actions").text).to include("Export All")
      expect(html.css(".bulk-action-bar .menu-header").map(&:text).join).to include("Bulk workflow")
    end

    it "omits group headings when none of their actions are permitted" do
      catalyst_sign_in(role: catalyst_role(DemoForm => %i[index show]))
      get "/catalyst/demo_forms"
      expect(response).to have_http_status(:ok)
      html = Nokogiri::HTML(response.body)
      expect(html.css(".bulk-action-bar .menu-header").map(&:text).join).not_to include("Bulk workflow")

      get "/catalyst/demo_forms/#{demo_form.id}"
      expect(response).to have_http_status(:ok)
      html = Nokogiri::HTML(response.body)
      expect(html.css(".entity-header__actions .menu-header").map(&:text).join).not_to include("Workflow")
    end

    it "preserves collection groups in desktop and mobile index controls" do
      export = Catalyst::Models::Action.find_by(model, name: "export_all")
      allow(export).to receive(:group_name).and_return("Exports")
      get "/catalyst/demo_forms"
      expect(response).to have_http_status(:ok)
      html = Nokogiri::HTML(response.body)
      expect(html.css(".entity-header__actions .custom-action-list .menu-header").map(&:text).join).to include("Exports")
      expect(html.css("ul[aria-labelledby='mobileActionsDropdown'] .menu-header").map(&:text).join).to include("Exports")
    end

    it "honors independent header and row placements" do
      action = Catalyst::Models::Action.find_by(model, name: "approve")
      allow(action).to receive(:show_in).and_return([:index_row])
      get "/catalyst/demo_forms/#{demo_form.id}"
      html = Nokogiri::HTML(response.body)
      expect(html.css(".entity-header__actions [data-bs-target^='#ApproveModal']")).to be_empty
      expect(html.at_css("dialog[id^='ApproveModal']")).to be_nil

      get "/catalyst/demo_forms/#{demo_form.id}/row_actions", headers: turbo_stream
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('data-fetch-modal-action-name-value="approve"', "Workflow")

      allow(action).to receive(:show_in).and_return([:show_header])
      get "/catalyst/demo_forms/#{demo_form.id}/row_actions", headers: turbo_stream
      expect(response.body).not_to include('data-fetch-modal-action-name-value="approve"')
    end

    it "passes the full filtered relation to collection endpoints without pagination" do
      FactoryBot.create_list(:demo_form, 22, :draft, user:)
      get "/catalyst/demo_forms/filtered_count", headers: {"Accept" => "application/json"}
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("count" => DemoForm.count)

      get "/catalyst/demo_forms/filtered_count", params: {filters: Catalyst::Utils.encode_filter_params(search: "Draft Form")}, headers: {"Accept" => "application/json"}
      expect(response.parsed_body).to eq("count" => 1)
    end

    it "applies action permissions and policy scope to collection endpoints" do
      FactoryBot.create(:demo_form, user:)
      allow(Catalyst::Authorization).to receive(:policy_scope).with("DemoForm", "filtered_count").and_return(DemoForm.where(id: demo_form.id))
      get "/catalyst/demo_forms/filtered_count", headers: {"Accept" => "application/json"}
      expect(response.parsed_body).to eq("count" => 1)

      catalyst_sign_in(role: catalyst_role(DemoForm => %i[index show]))
      get "/catalyst/demo_forms/filtered_count", headers: {"Accept" => "application/json"}
      expect(response).to redirect_to("/catalyst/access-denied")
    end

    it "exports the authorized relation rather than querying all records in the handler" do
      other = FactoryBot.create(:demo_form, user:)
      allow(Catalyst::Authorization).to receive(:policy_scope).with("DemoForm", "export_all").and_return(DemoForm.where(id: demo_form.id))
      get "/catalyst/demo_forms/export_all", headers: {"Accept" => "application/json"}
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.pluck("id")).to include(demo_form.id)
      expect(response.parsed_body.pluck("id")).not_to include(other.id)

      get "/catalyst/demo_forms/export_all"
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      expect(response.parsed_body.pluck("id")).to eq([demo_form.id])
    end
  end

  def approve(headers = {})
    patch catalyst_path(DemoForm, :approve, demo_form), headers:
  end

  describe "approve" do
    it "publishes the form" do
      expect(catalyst_run(demo_form, :approve)).to succeed
      expect(demo_form.reload.status).to eq("published")
    end

    it "redirects turbo stream requests with see other" do
      approve(turbo_stream)

      expect(response).to have_http_status(:see_other)
      expect(response.location).to include("/catalyst/demo_forms/#{demo_form.id}")
      expect(demo_form.reload.status).to eq("published")
    end

    context "when the code block returns a record with errors" do
      before do
        allow_any_instance_of(DemoForm).to receive(:update!) { |form| form.errors.add(:base, "cannot be approved") }
      end

      it "fails with the record's errors" do
        expect(catalyst_run(demo_form, :approve)).to fail_with("cannot be approved")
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
        approve("Referer" => "/catalyst/demo_forms")

        expect(response).to redirect_to("/catalyst/demo_forms#row-#{demo_form.id}")
        expect(flash[:alert]).to include("cannot be approved")
      end
    end

    context "when the code block raises" do
      before do
        allow_any_instance_of(DemoForm).to receive(:update!).and_raise("approval exploded")
      end

      it "fails with the exception's message" do
        expect(catalyst_run(demo_form, :approve)).to fail_with("approval exploded")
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
        action = Catalyst::Model.find_by(name: "DemoForm").find_action(:approve)
        allow(action).to receive_messages(success_message: ->(record) { "#{record.name} was approved" })
      end

      it "uses the String as the alert body" do
        approve("Referer" => "/catalyst/demo_forms")

        expect(flash[:success]).to include("Draft Form was approved")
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
        patch catalyst_path(DemoForm, :bulk_upload_media, demo_form),
          params: {demo_form: {attachments: [blob.signed_id, png_blob.signed_id]}},
          headers: turbo_stream
      end.to change { demo_form.sub_forms.reload.count }.by(2)

      expect(response).to have_http_status(:see_other)
      expect(demo_form.sub_forms.pluck(:name)).to match_array(%w[cirque.jpg mountains.png])
      expect(demo_form.sub_forms.map { |sub_form| sub_form.attachment.attached? }).to all(be(true))
    end

    it "keeps previously uploaded media items" do
      FactoryBot.create(:sub_form, :with_attachment, demo_form:, name: "existing.jpg")

      expect do
        patch catalyst_path(DemoForm, :bulk_upload_media, demo_form),
          params: {demo_form: {attachments: [blob.signed_id]}},
          headers: turbo_stream
      end.to change { demo_form.sub_forms.reload.count }.from(1).to(2)
    end

    context "when a file fails to attach partway through" do
      it "rolls back the media records created earlier in the loop" do
        expect do
          patch catalyst_path(DemoForm, :bulk_upload_media, demo_form),
            params: {demo_form: {attachments: [blob.signed_id, "invalid-signed-id"]}},
            headers: turbo_stream
        end.not_to change(SubForm, :count)

        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end
end
