require "rails_helper"

RSpec.describe CmAdmin::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  render_views

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, name: "Original name", user:) }
  let(:body_target) { "dialog[open] [id='cm-custom-action-body-quick_edit-#{demo_form.id}']" }

  def submit_quick_edit(name:, accept:)
    request.headers["Accept"] = accept
    post :quick_edit, params: {use_route: "cm_admin/demo_forms", id: demo_form.id, demo_form: {name:, status: "draft"}}
  end

  before { sign_in user }

  describe "POST #quick_edit from the modal (Turbo Stream accepted)" do
    let(:accept) { "text/vnd.turbo-stream.html, application/json" }

    context "when the code block raises a validation error" do
      before { submit_quick_edit(name: "", accept:) }

      it "replaces the open modal's body with the error alert and the form" do
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")

        stream = Nokogiri::HTML.fragment(response.body).at_css("turbo-stream")
        expect(stream["action"]).to eq("replace")
        expect(stream["targets"]).to eq(body_target)

        body = Nokogiri::HTML.fragment(stream.at_css("template").inner_html)
        alert = body.at_css(".dialog-body[data-cm-modal-body] > .alert.theme-danger[data-behaviour='modal-error-container']")
        expect(alert.at_css(".alert-heading").text).to eq("Quick Edit was unsuccessful")
        expect(alert.at_css(".alert-banner-text").text).to include("Name can't be blank")
        expect(body.at_css("form input[name='demo_form[name]']")["value"]).to be_blank
        expect(body.text).to include("Form Name can't be blank")
        expect(body.at_css(".dialog-footer")).to be_nil
      end

      it "does not leave a flash message for the next page" do
        expect(flash).to be_empty
      end
    end

    context "when the code block returns a record with errors" do
      before do
        allow_any_instance_of(DemoForm).to receive(:update!) do |record, attributes|
          record.assign_attributes(attributes)
          record.errors.add(:name, "<b>is taken</b>")
          record
        end
        submit_quick_edit(name: "Typed name", accept:)
      end

      it "keeps the submitted values and escapes the error messages" do
        expect(response).to have_http_status(:unprocessable_entity)

        body = Nokogiri::HTML.fragment(Nokogiri::HTML.fragment(response.body).at_css("template").inner_html)
        expect(body.at_css("form input[name='demo_form[name]']")["value"]).to eq("Typed name")
        expect(body.at_css(".alert.theme-danger .alert-banner-text li").text).to eq("Name <b>is taken</b>")
        expect(body.at_css(".alert.theme-danger b")).to be_nil
      end
    end

    it "keeps the JSON redirect on success" do
      submit_quick_edit(name: "Renamed", accept:)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("status" => "success")
      expect(demo_form.reload.name).to eq("Renamed")
    end
  end

  it "still returns a JSON error to JSON-only requests" do
    submit_quick_edit(name: "", accept: "application/json")

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body).to include("status" => "error", "message" => "Validation failed: Name can't be blank")
  end
end
