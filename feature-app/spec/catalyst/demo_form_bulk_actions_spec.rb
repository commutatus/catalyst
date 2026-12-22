require "rails_helper"

RSpec.describe "DemoForm bulk actions", type: :request do
  let(:user) { catalyst_sign_in }
  let(:turbo_stream) { {"Accept" => "text/vnd.turbo-stream.html", "Referer" => "/catalyst/demo_forms"} }
  let!(:draft_form) { FactoryBot.create(:demo_form, :draft, user:) }
  let!(:rejected_form) { FactoryBot.create(:demo_form, status: :rejected, user:) }
  let(:rejection) { "#{rejected_form.id} - Status can publish only from draft status" }

  def post_bulk(action, records, headers: turbo_stream, **params)
    post catalyst_path(DemoForm, action), params: {selected_ids: records.map(&:id).join(","), **params}, headers:
  end

  describe "bulk_publish_with_banner" do
    it "publishes only selected records" do
      unselected = FactoryBot.create(:demo_form, :draft, user:)

      expect(catalyst_run_bulk(DemoForm, :bulk_publish_with_banner, [draft_form])).to succeed
      expect(draft_form.reload).to be_published
      expect(unselected.reload).to be_draft
    end
  end

  describe "bulk_approve" do
    context "when all records succeed" do
      it "publishes them" do
        other_draft = FactoryBot.create(:demo_form, :draft, user:)

        expect(catalyst_run_bulk(DemoForm, :bulk_approve, [draft_form, other_draft])).to succeed
        expect([draft_form.reload, other_draft.reload]).to all(be_published)
      end

      it "redirects turbo stream requests with see other" do
        post_bulk(:bulk_approve, [draft_form])

        expect(response).to redirect_to("/catalyst/demo_forms?selected_ids=#{draft_form.id}")
        expect(response).to have_http_status(:see_other)
      end
    end

    context "when all records fail" do
      it "fails for each record" do
        result = catalyst_run_bulk(DemoForm, :bulk_approve, [rejected_form])

        expect(result).to fail_for(rejected_form).with_message("Status can publish only from draft status")
        expect(rejected_form.reload).to be_rejected
      end

      it "renders the error alert in the modal via turbo stream" do
        post_bulk(:bulk_approve, [rejected_form])

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include("targets=\"[data-modal-alerts-for=&#39;bulk_approve&#39;]\"")
        expect(response.body).to include("Approve was unsuccessful")
        expect(response.body).to include("fa fa-circle-xmark")
        expect(response.body).to include("1 row was unsuccessful")
        expect(response.body).to include(rejection)
      end
    end

    context "when some records succeed and some fail" do
      it "reports each outcome" do
        result = catalyst_run_bulk(DemoForm, :bulk_approve, [draft_form, rejected_form])

        expect(result).to fail_for(rejected_form)
        expect(result).not_to fail_for(draft_form)
        expect(draft_form.reload).to be_published
      end

      it "redirects HTML requests with both alerts" do
        post_bulk(:bulk_approve, [draft_form, rejected_form], headers: {"Referer" => "/catalyst/demo_forms"})

        expect(response).to redirect_to("/catalyst/demo_forms?selected_ids=#{rejected_form.id}")
        expect(flash["custom_action_success"]).to include("1 rows were processed successfully")
        expect(flash["custom_action_error"]).to include(rejection)
      end

      it "renders both alerts in the modal via turbo stream" do
        post_bulk(:bulk_approve, [draft_form, rejected_form])

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).to include("Approve was successful")
        expect(response.body).to include("1 rows were processed successfully")
        expect(response.body).to include("Approve was unsuccessful")
        expect(response.body).to include(rejection)
      end
    end

    context "in bulk execution mode" do
      before do
        action = Catalyst::Model.find_by(name: "DemoForm").find_action(:bulk_approve)
        allow(action).to receive_messages(execution_mode: :bulk, code_block: ->(_ids) { raise "All records failed" })
      end

      it "reports the real number of failed records" do
        post_bulk(:bulk_approve, [draft_form, rejected_form, FactoryBot.create(:demo_form, user:)])

        expect(response.body).to include("3 rows were unsuccessful")
      end
    end
  end

  describe "bulk_status_update, which defines a custom error_message body" do
    it "uses the custom body without appending the failure list" do
      post_bulk(:bulk_status_update, [rejected_form], demo_form: {status: "published"})

      expect(response.body).to include("1 demo form(s) failed to update with the selected status.")
      expect(response.body).not_to include("<ul>")
    end
  end

  describe "success_message and error_message that return a String" do
    before do
      action = Catalyst::Model.find_by(name: "DemoForm").find_action(:bulk_approve)
      allow(action).to receive_messages(
        success_message: ->(_records) { "Every selected form was approved" },
        error_message: ->(_records) { "No selected form could be approved" }
      )
    end

    it "uses the String as the success alert body" do
      post_bulk(:bulk_approve, [draft_form], headers: {"Referer" => "/catalyst/demo_forms"})

      expect(flash["custom_action_success"]).to include("Every selected form was approved")
    end

    it "uses the String as the error alert body instead of the failure list" do
      post_bulk(:bulk_approve, [rejected_form])

      expect(response.body).to include("No selected form could be approved")
      expect(response.body).not_to include("<ul>")
    end

    it "raises a DSL error when the message returns something else" do
      action = Catalyst::Model.find_by(name: "DemoForm").find_action(:bulk_approve)
      service = Catalyst::Actions::Bulk.new(action:, ar_model: DemoForm, params: {}, controller: nil)

      expect { service.send(:alert_hash, [:unexpected], :success_message) }.to raise_error(
        ArgumentError, "Approve success_message must return a Hash like {header:, body:, icon:} or a String, got Array"
      )
    end
  end

  describe "bulk_delete, which is not a modal" do
    before do
      allow_any_instance_of(DemoForm).to receive(:destroy!).and_raise("cannot be deleted")
    end

    it "updates the page-level alerts region via turbo stream and queues a flash" do
      post_bulk(:bulk_delete, [draft_form])

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include("targets=\"[data-behaviour=&#39;action-alerts-container&#39;]\"")
      expect(response.body).to include("Delete was unsuccessful")
      expect(flash.keys).to include("custom_action_error")
    end
  end
end
