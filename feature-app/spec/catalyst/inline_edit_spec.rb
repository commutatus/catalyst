require "rails_helper"

RSpec.describe Catalyst::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { {use_route: "catalyst/demo_forms"} }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, name: "Draft Record", age: 25, user:) }

  before { sign_in user }

  describe "PATCH #update with inline_field" do
    def inline_params(field:, value:)
      merge_params(id: demo_form.id, demo_form: {field => value}, inline_field: field.to_s, inline_model: "DemoForm")
    end

    context "with a string field configured for inline edit" do
      before do
        patch :update, params: inline_params(field: "name", value: "Updated Name"), format: :json
      end

      it "returns an OK status response" do
        expect(response).to have_http_status(:ok)
      end

      it "updates the record through the normal save flow" do
        expect(demo_form.reload.name).to eq("Updated Name")
      end

      it "returns the rendered display value" do
        body = response.parsed_body
        expect(body["message"]).to include("was updated")
        expect(body["display"]).to include("Updated Name")
      end

      it "returns the stored value" do
        expect(response.parsed_body["value"]).to eq("Updated Name")
      end

      it "records an audit trail entry for the update" do
        expect(demo_form.versions.last&.event).to eq("update")
      end
    end

    context "with an enum field configured for inline edit" do
      before do
        patch :update, params: inline_params(field: "status", value: "published"), format: :json
      end

      it "updates the enum value" do
        expect(demo_form.reload.status).to eq("published")
      end

      it "returns the re-rendered badge markup" do
        expect(response.parsed_body["display"]).to include("PUBLISHED")
      end
    end

    context "with a boolean field configured for inline edit" do
      it "toggles the value to false" do
        patch :update, params: inline_params(field: "is_active", value: false), format: :json
        expect(response).to have_http_status(:ok)
        expect(demo_form.reload.is_active).to eq(false)
      end

      it "toggles the value to true" do
        demo_form.update!(is_active: false)
        patch :update, params: inline_params(field: "is_active", value: true), format: :json
        expect(response).to have_http_status(:ok)
        expect(demo_form.reload.is_active).to eq(true)
      end
    end

    context "with a field that is not configured for inline edit" do
      it "returns unprocessable entity and leaves the record unchanged" do
        patch :update, params: inline_params(field: "age", value: 99), format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(demo_form.reload.age).to eq(25)
      end
    end

    context "with a field hidden by display_if on the edit form" do
      it "returns unprocessable entity and leaves the record unchanged" do
        demo_form.update!(is_active: false)
        patch :update, params: inline_params(field: "description", value: "Sneaky"), format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(demo_form.reload.description).not_to eq("Sneaky")
      end
    end

    context "with a field flagged inline_edit that is not on the edit form" do
      it "returns unprocessable entity and leaves the record unchanged" do
        demo_form.update!(api_token: "original-token")
        patch :update, params: inline_params(field: "api_token", value: "forged-token"), format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(demo_form.reload.api_token).to eq("original-token")
      end
    end

    context "when validations fail" do
      it "returns unprocessable entity with the validation message" do
        patch :update, params: inline_params(field: "name", value: ""), format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body["message"]).to include("Name can't be blank")
        expect(demo_form.reload.name).to eq("Draft Record")
      end
    end

    context "when the saved value contains HTML" do
      before do
        patch :update, params: inline_params(field: "name", value: "<img src=x onerror=alert(1)>"),
          format: :json
      end

      it "escapes the returned display value" do
        expect(response.parsed_body["display"]).not_to include("<img src=x")
        expect(response.parsed_body["display"]).to include("&lt;img src=x")
      end
    end

    context "when the record does not exist" do
      it "raises record not found" do
        expect do
          patch :update,
            params: merge_params(id: 0, demo_form: {name: "x"}, inline_field: "name", inline_model: "DemoForm"),
            format: :json
        end.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    context "when the user has no update permission" do
      let(:user) { FactoryBot.create(:user) }

      it "responds forbidden with a message and leaves the record unchanged" do
        patch :update, params: inline_params(field: "name", value: "Nope"), format: :json
        expect(response).to have_http_status(:forbidden)
        expect(response.parsed_body["message"]).to be_present
        expect(demo_form.reload.name).to eq("Draft Record")
      end
    end
  end
end

RSpec.describe Catalyst::EmployeeLeaveBalanceController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { {use_route: "catalyst/employee_leave_balances"} }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:leave_balance) { FactoryBot.create(:employee_leave_balance, user:) }

  before { sign_in user }

  describe "PATCH #update with inline_field declared on a parent tab" do
    it "updates the field flagged inline_edit on the declaring model" do
      patch :update,
        params: merge_params(id: leave_balance.id, employee_leave_balance: {total_credited: 15},
          inline_field: "total_credited", inline_model: "User"),
        format: :json

      expect(response).to have_http_status(:ok)
      expect(leave_balance.reload.total_credited).to eq(15)
      expect(response.parsed_body["value"]).to eq("15.0")
    end

    it "rejects an inline_model whose views don't list this model" do
      patch :update,
        params: merge_params(id: leave_balance.id, employee_leave_balance: {total_credited: 15},
          inline_field: "total_credited", inline_model: "Job"),
        format: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(leave_balance.reload.total_credited).not_to eq(15)
    end

    it "rejects a field not flagged on the declaring model" do
      patch :update,
        params: merge_params(id: leave_balance.id, employee_leave_balance: {used_leaves: 5},
          inline_field: "used_leaves", inline_model: "User"),
        format: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(leave_balance.reload.used_leaves).not_to eq(5)
    end
  end
end
