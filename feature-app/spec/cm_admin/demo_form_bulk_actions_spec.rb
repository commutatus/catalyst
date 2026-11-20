require "rails_helper"

RSpec.describe CmAdmin::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  render_views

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

      it "redirects turbo stream requests with see other" do
        patch :bulk_approve, params: request_params, format: :turbo_stream

        expect(response).to redirect_to("/cm_admin/demo_forms")
        expect(response).to have_http_status(:see_other)
      end
    end

    context "when all records fail" do
      let(:successful_records) { [] }
      let(:failed_records) { [failure_record] }

      it "renders the error alert in the modal via turbo stream" do
        patch :bulk_approve, params: request_params, format: :turbo_stream

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include("targets=\"[data-modal-alerts-for=&#39;bulk_approve&#39;]\"")
        expect(response.body).to include("Approve was unsuccessful")
        expect(response.body).to include("fa fa-circle-xmark")
        expect(response.body).to include("1 row was unsuccessful")
        expect(response.body).to include("Bravo - Name can't be blank")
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

      it "renders both alerts in the modal via turbo stream" do
        patch :bulk_approve, params: request_params, format: :turbo_stream

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include("Approve was successful")
        expect(response.body).to include("1 rows were processed successfully")
        expect(response.body).to include("Approve was unsuccessful")
        expect(response.body).to include("Bravo - Name can't be blank")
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
          alert_type: :flash, display_type: :modal, partial: nil)
      end

      before do
        allow(CmAdmin::Models::Action).to receive(:find_by).and_return(action_double)
      end

      it "uses the custom body without appending the failure list" do
        patch :bulk_approve, params: request_params, format: :turbo_stream

        expect(response.body).to include("Custom failure body")
        expect(response.body).not_to include("<ul>")
      end
    end

    context "when the action is not a modal" do
      let(:successful_records) { [] }
      let(:failed_records) { [failure_record] }
      let(:action_double) do
        double("action", controller_action_name: "cm_bulk_action", action_type: :bulk_action,
          name: "bulk_approve", formatted_name: "Approve",
          success_message: ->(_records) {}, error_message: ->(_records) {},
          alert_type: :banner, display_type: :button, partial: nil)
      end

      before do
        allow(CmAdmin::Models::Action).to receive(:find_by).and_return(action_double)
      end

      it "updates the page-level alerts region via turbo stream and queues a flash" do
        patch :bulk_approve, params: request_params, format: :turbo_stream

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include("targets=\"[data-behaviour=&#39;action-alerts-container&#39;]\"")
        expect(response.body).to include("Approve was unsuccessful")
        expect(flash.keys).to include("custom_action_error")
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
        patch :bulk_approve, params: request_params, format: :turbo_stream

        expect(response.body).to include("3 rows were unsuccessful")
      end
    end
  end
end
