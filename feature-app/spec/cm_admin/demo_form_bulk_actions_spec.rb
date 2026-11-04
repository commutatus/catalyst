require "rails_helper"

RSpec.describe CmAdmin::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { {use_route: "cm_admin/demo_forms"} }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_forms) { FactoryBot.create_list(:demo_form, 2, user:) }
  let(:request_params) { default_params.merge(selected_ids: demo_forms.map(&:id).join(",")) }

  let(:success_record) { double("success_record", row_identifier: "Alpha") }
  let(:failure_record) do
    double("failure_record", row_identifier: "Bravo", formatted_error_message: "Bravo - Name can't be blank",
      error_message: "Name can't be blank", failed_id: demo_forms.last.id)
  end

  let(:bulk_result) do
    CmAdmin::Actions::Bulk::Result.new(
      successful_records:, failed_records:,
      redirect_url: URI.parse("/cm_admin/demo_forms"),
      action_name: "Approve", execution_mode: :individual
    )
  end

  before do
    sign_in user
    allow_any_instance_of(CmAdmin::Actions::Bulk).to receive(:process).and_return(bulk_result)
  end

  describe "PATCH #bulk_approve" do
    context "when all records succeed" do
      let(:successful_records) { [success_record] }
      let(:failed_records) { [] }

      it "returns a success payload" do
        patch :bulk_approve, params: request_params, format: :json

        body = response.parsed_body
        expect(response).to have_http_status(:ok)
        expect(body["status"]).to eq("success")
        expect(body["redirect_url"]).to be_present
      end
    end

    context "when all records fail" do
      let(:successful_records) { [] }
      let(:failed_records) { [failure_record] }

      it "returns an error payload with header and icon" do
        patch :bulk_approve, params: request_params, format: :json

        body = response.parsed_body
        expect(response).to have_http_status(:unprocessable_entity)
        expect(body["status"]).to eq("error")
        expect(body["error_header"]).to eq("Approve was unsuccessful")
        expect(body["error_icon"]).to eq("fa fa-circle-xmark")
        expect(body["message"]).to include("1 row was unsuccessful")
        expect(body["message"]).to include("Bravo - Name can't be blank")
      end
    end

    context "when some records succeed and some fail" do
      let(:successful_records) { [success_record] }
      let(:failed_records) { [failure_record] }

      it "redirects HTML requests with both alerts" do
        expect(controller).to receive(:set_alert).with(type: :success, header: nil,
          message: "1 rows were processed successfully", icon: "fa fa-check-circle").and_call_original
        expect(controller).to receive(:set_alert).with(type: :error, header: nil,
          message: include("Bravo - Name can't be blank"), icon: "fa fa-circle-xmark").and_call_original

        patch :bulk_approve, params: request_params, format: :html

        expect(response).to redirect_to("/cm_admin/demo_forms")
        expect(flash.keys).to include("custom_action_success", "custom_action_error")
      end

      it "returns a partial_success payload with both banners" do
        patch :bulk_approve, params: request_params, format: :json

        body = response.parsed_body
        expect(body["status"]).to eq("partial_success")
        expect(body["success_header"]).to eq("Approve was successful")
        expect(body["success_message"]).to be_present
        expect(body["success_icon"]).to eq("fa fa-check-circle")
        expect(body["error_header"]).to eq("Approve was unsuccessful")
        expect(body["message"]).to include("Bravo - Name can't be blank")
      end
    end

    context "when the action defines a custom error_message body" do
      let(:successful_records) { [] }
      let(:failed_records) { [failure_record] }
      let(:action_double) do
        double("action", controller_action_name: "cm_bulk_action", action_type: :bulk_action,
          name: "bulk_approve", formatted_name: "Approve",
          success_message: ->(_records) {},
          error_message: ->(_records) { {body: "Custom failure body"} },
          alert_type: :flash)
      end

      before do
        allow(CmAdmin::Models::Action).to receive(:find_by).and_return(action_double)
      end

      it "uses the custom body without appending the failure list" do
        patch :bulk_approve, params: request_params, format: :json

        body = response.parsed_body
        expect(body["message"]).to eq("Custom failure body")
        expect(body["message"]).not_to include("<ul>")
      end
    end

    context "in bulk execution mode" do
      let(:successful_records) { [] }
      let(:failed_records) do
        [double("failure_record", row_identifier: %w[Alpha Bravo Charlie],
          formatted_error_message: "All records failed",
          error_message: "All records failed",
          failed_id: %w[1 2 3])]
      end
      let(:bulk_result) do
        CmAdmin::Actions::Bulk::Result.new(
          successful_records:, failed_records:,
          redirect_url: URI.parse("/cm_admin/demo_forms"),
          action_name: "Approve", execution_mode: :bulk
        )
      end

      it "reports the real number of failed records" do
        patch :bulk_approve, params: request_params, format: :json

        expect(response.parsed_body["message"]).to include("3 rows were unsuccessful")
      end
    end
  end
end
