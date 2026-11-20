require "rails_helper"

RSpec.describe CmAdmin::LeaveRequestController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { {use_route: "cm_admin/leave_requests"} }
  let(:monday) { Date.current.next_occurring(:monday) }

  let!(:admin_role) { CmRole.find_or_create_by(name: "Test Leave Admin") }
  let!(:employee_role) { CmRole.find_or_create_by(name: "Test Leave Employee") }
  let!(:no_access_role) { CmRole.find_or_create_by(name: "Test Leave No Access") }

  let!(:admin_user) { FactoryBot.create(:user, cm_role: admin_role) }
  let!(:employee) { FactoryBot.create(:user, cm_role: employee_role) }
  let!(:other_user) { FactoryBot.create(:user, cm_role: no_access_role) }
  let!(:no_access_user) { FactoryBot.create(:user, cm_role: no_access_role) }

  let!(:calendar_years) do
    [Date.current.year, Date.current.year + 1].map do |year|
      FactoryBot.create(:constant, :calendar_year, name: year.to_s)
    end
  end

  let!(:leave_type) { FactoryBot.create(:leave_type) }
  # Leave balances are per calendar year, and the monday-anchored request dates below can land in the next year
  let(:calendar_years) do
    [Date.current.year, Date.current.year + 1].map do |year|
      Constant.find_or_create_by!(name: year.to_s, constant_type: :calendar_year)
    end
  end
  let!(:own_balance) do
    calendar_years.map do |calendar_year|
      FactoryBot.create(:employee_leave_balance, user: employee, leave_type:, calendar_year:, total_credited: 20)
    end
  end
  let!(:other_balance) do
    calendar_years.map do |calendar_year|
      FactoryBot.create(:employee_leave_balance, user: other_user, leave_type:, calendar_year:, total_credited: 20)
    end
  end
  let!(:own_request) { FactoryBot.create(:leave_request, user: employee, leave_type:) }
  let!(:other_request) do
    FactoryBot.create(:leave_request, user: other_user, leave_type:,
      start_date: monday + 3.weeks, end_date: monday + 3.weeks)
  end

  before do
    CmPermission.where(cm_role_id: [admin_role.id, employee_role.id, no_access_role.id]).destroy_all

    %w[index show new create edit update destroy cancel].each do |action|
      CmPermission.find_or_create_by(cm_role_id: admin_role.id, ar_model_name: "LeaveRequest", action_name: action) do |permission|
        permission.scope_name = "all"
      end
      CmPermission.find_or_create_by(cm_role_id: employee_role.id, ar_model_name: "LeaveRequest", action_name: action) do |permission|
        permission.scope_name = "user_only"
      end
    end
  end

  describe "scoped permission enforcement (user_only)" do
    before { sign_in employee }

    it "lists only the employee's own leave requests on index" do
      get :index, params: default_params

      records = assigns(:ar_object).data
      expect(records).to include(own_request)
      expect(records).not_to include(other_request)
    end

    it "allows show on own record" do
      get :show, params: default_params.merge(id: own_request.id)

      expect(response).to have_http_status(:ok)
    end

    it "does not expose another user's record on show" do
      expect {
        get :show, params: default_params.merge(id: other_request.id)
      }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "does not expose another user's record on edit" do
      expect {
        get :edit, params: default_params.merge(id: other_request.id)
      }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "does not update another user's record" do
      expect {
        patch :update, params: default_params.merge(
          id: other_request.id,
          leave_request: {reason: "Changed by out-of-scope user"}
        )
      }.to raise_error(ActiveRecord::RecordNotFound)

      expect(other_request.reload.reason).not_to eq("Changed by out-of-scope user")
    end

    it "does not move an in-scope record outside the scope via update" do
      expect {
        patch :update, params: default_params.merge(
          id: own_request.id,
          leave_request: {user_id: other_user.id}
        )
      }.not_to change { own_request.reload.user_id }
    end

    it "does not move an in-scope record out of scope by nulling the scoped attribute" do
      expect {
        patch :update, params: default_params.merge(
          id: own_request.id,
          leave_request: {user_id: nil}
        )
      }.not_to change { own_request.reload.user_id }
    end

    it "does not destroy another user's record" do
      expect {
        expect {
          delete :destroy, params: default_params.merge(id: other_request.id)
        }.to raise_error(ActiveRecord::RecordNotFound)
      }.not_to change(LeaveRequest, :count)
    end

    it "does not run member custom actions on another user's record" do
      expect {
        patch :cancel, params: default_params.merge(id: other_request.id)
      }.to raise_error(ActiveRecord::RecordNotFound)

      expect(other_request.reload.status).to eq("pending")
    end

    it "does not create a record for another user" do
      leave_params = FactoryBot.attributes_for(:leave_request).merge(
        user_id: other_user.id, leave_type_id: leave_type.id,
        start_date: monday + 5.weeks, end_date: monday + 5.weeks
      )

      expect {
        post :create, params: default_params.merge(leave_request: leave_params)
      }.not_to change(LeaveRequest, :count)
    end

    it "allows the employee to manage their own record" do
      patch :update, params: default_params.merge(
        id: own_request.id,
        leave_request: {reason: "Updated my own request"}
      )

      expect(response).to have_http_status(:found)
      expect(own_request.reload.reason).to eq("Updated my own request")
    end

    it "allows the employee to run custom actions on their own record" do
      patch :cancel, params: default_params.merge(id: own_request.id)

      expect(own_request.reload.status).to eq("cancelled")
    end
  end

  describe "non-verifiable scope enforcement (approved_or_availed)" do
    let!(:scoped_role) { CmRole.find_or_create_by(name: "Test Leave Complex Scope") }
    let!(:scoped_user) { FactoryBot.create(:user, cm_role: scoped_role) }
    let!(:scoped_balance) do
      calendar_years.map do |calendar_year|
        FactoryBot.create(:employee_leave_balance, user: scoped_user, leave_type:, calendar_year:, total_credited: 20)
      end
    end
    let!(:scoped_request) do
      FactoryBot.create(:leave_request, user: scoped_user, leave_type:, status: :approved,
        start_date: monday + 6.weeks, end_date: monday + 6.weeks)
    end

    before do
      sign_in scoped_user

      %w[index show new create edit update destroy].each do |action|
        CmPermission.find_or_create_by(cm_role_id: scoped_role.id, ar_model_name: "LeaveRequest", action_name: action) do |permission|
          permission.scope_name = "approved_or_availed"
        end
      end
    end

    it "allows an update that keeps the request in scope" do
      patch :update, params: default_params.merge(
        id: scoped_request.id,
        leave_request: {reason: "Updated while approved"}
      )

      expect(scoped_request.reload.reason).to eq("Updated while approved")
    end

    it "allows a status change that stays in scope" do
      patch :update, params: default_params.merge(id: scoped_request.id, leave_request: {status: "availed"})

      expect(scoped_request.reload.status).to eq("availed")
    end

    it "rejects a status change that moves the request out of scope" do
      expect {
        patch :update, params: default_params.merge(id: scoped_request.id, leave_request: {status: "pending"})
      }.not_to change { scoped_request.reload.status }
    end

    it "denies creates it cannot verify stay in scope" do
      leave_params = FactoryBot.attributes_for(:leave_request).merge(
        user_id: scoped_user.id, leave_type_id: leave_type.id,
        start_date: monday + 8.weeks, end_date: monday + 8.weeks
      )

      expect {
        post :create, params: default_params.merge(leave_request: leave_params)
      }.not_to change(LeaveRequest, :count)
    end
  end

  describe "full access (scope: all)" do
    before { sign_in admin_user }

    it "updates another user's record" do
      patch :update, params: default_params.merge(
        id: other_request.id,
        leave_request: {reason: "Updated by admin"}
      )

      expect(response).to have_http_status(:found)
      expect(other_request.reload.reason).to eq("Updated by admin")
    end

    it "runs member custom actions on another user's record" do
      patch :cancel, params: default_params.merge(id: other_request.id)

      expect(other_request.reload.status).to eq("cancelled")
    end

    it "destroys another user's record" do
      expect {
        delete :destroy, params: default_params.merge(id: other_request.id)
      }.to change(LeaveRequest, :count).by(-1)
    end
  end

  describe "no permission" do
    before { sign_in no_access_user }

    it "redirects to access denied on index" do
      get :index, params: default_params

      expect(response).to redirect_to("/cm_admin/access-denied")
    end
  end
end
