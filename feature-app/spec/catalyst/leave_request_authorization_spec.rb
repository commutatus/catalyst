require "rails_helper"

RSpec.describe "LeaveRequest authorization", type: :request do
  context "when the role has no permissions" do
    it_behaves_like "catalyst access", LeaveRequest, allowed: []
  end

  context "when the role manages leave requests but cannot approve them" do
    it_behaves_like "catalyst access", LeaveRequest, allowed: %i[index show new edit destroy cancel]
  end

  context "when the role has every permission" do
    it_behaves_like "catalyst access", LeaveRequest, allowed: :all
  end
end

RSpec.describe "LeaveRequest policy scopes", type: :request do
  let(:monday) { Date.current.next_occurring(:monday) }

  let(:managed_actions) { %i[index show new edit destroy cancel] }
  let!(:admin_role) { catalyst_role(LeaveRequest => managed_actions) }
  let!(:employee_role) { catalyst_role(LeaveRequest => managed_actions.index_with(:user_only)) }
  let!(:no_access_role) { catalyst_role }

  let!(:admin_user) { FactoryBot.create(:user, ct_role: admin_role) }
  let!(:employee) { FactoryBot.create(:user, ct_role: employee_role) }
  let!(:other_user) { FactoryBot.create(:user, ct_role: no_access_role) }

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

  describe "scoped permission enforcement (user_only)" do
    before { catalyst_sign_in(employee) }

    it "lists only the employee's own leave requests on index" do
      expect(catalyst_index(LeaveRequest)).to list_records(own_request)
    end

    it "allows show and edit on the employee's own record" do
      expect(employee).to be_allowed_to(:show, own_request)
      expect(employee).to be_allowed_to(:edit, own_request)
    end

    it "does not expose another user's record on show or edit" do
      expect(catalyst_access(other_request, :show)).to eq(:not_found)
      expect(catalyst_access(other_request, :edit)).to eq(:not_found)
    end

    it "does not offer actions on another user's record" do
      expect(own_request).to offer_action(:edit)
      expect(other_request).not_to offer_action(:edit)
    end

    it "does not update another user's record" do
      patch catalyst_path(LeaveRequest, :update, other_request), params: {leave_request: {reason: "Changed by out-of-scope user"}}

      expect(response).to have_http_status(:not_found)

      expect(other_request.reload.reason).not_to eq("Changed by out-of-scope user")
    end

    context "when the model lets the form set the user" do
      before do
        allow(Catalyst::Model.find_by(name: "LeaveRequest")).to receive(:additional_permitted_fields).and_return([:user_id])
      end

      it "does not move an in-scope record outside the scope via update" do
        expect {
          patch catalyst_path(LeaveRequest, :update, own_request), params: {leave_request: {user_id: other_user.id}}
        }.not_to change { own_request.reload.user_id }
      end

      it "does not move an in-scope record out of scope by nulling the scoped attribute" do
        expect {
          patch catalyst_path(LeaveRequest, :update, own_request), params: {leave_request: {user_id: nil}}
        }.not_to change { own_request.reload.user_id }
      end

      it "does not create a record for another user" do
        leave_params = FactoryBot.attributes_for(:leave_request).merge(
          user_id: other_user.id, leave_type_id: leave_type.id,
          start_date: monday + 5.weeks, end_date: monday + 5.weeks
        )

        expect {
          post catalyst_path(LeaveRequest, :create), params: {leave_request: leave_params}
        }.not_to change(LeaveRequest, :count)
      end
    end

    it "creates the request for the employee when the form hides the user field" do
      leave_params = FactoryBot.attributes_for(:leave_request).merge(
        user_id: other_user.id, leave_type_id: leave_type.id,
        start_date: monday + 5.weeks, end_date: monday + 5.weeks
      )

      post catalyst_path(LeaveRequest, :create), params: {leave_request: leave_params}

      expect(LeaveRequest.order(:id).last).to have_attributes(user_id: employee.id, start_date: monday + 5.weeks)
    end

    it "does not destroy another user's record" do
      expect {
        delete catalyst_path(LeaveRequest, :destroy, other_request)

        expect(response).to have_http_status(:not_found)
      }.not_to change(LeaveRequest, :count)
    end

    it "does not run member custom actions on another user's record" do
      result = catalyst_run(other_request, :cancel)

      expect(result).not_to succeed
      expect(response).to have_http_status(:not_found)
      expect(other_request.reload.status).to eq("pending")
    end

    it "allows the employee to manage their own record" do
      patch catalyst_path(LeaveRequest, :update, own_request), params: {leave_request: {reason: "Updated my own request"}}

      expect(response).to have_http_status(:found)
      expect(own_request.reload.reason).to eq("Updated my own request")
    end

    it "allows the employee to run custom actions on their own record" do
      expect(catalyst_run(own_request, :cancel)).to succeed
      expect(own_request.reload.status).to eq("cancelled")
    end
  end

  describe "non-verifiable scope enforcement (approved_or_availed)" do
    let!(:scoped_role) { catalyst_role(LeaveRequest => %i[index show new edit destroy].index_with(:approved_or_availed)) }
    let!(:scoped_user) { FactoryBot.create(:user, ct_role: scoped_role) }
    let!(:scoped_balance) do
      calendar_years.map do |calendar_year|
        FactoryBot.create(:employee_leave_balance, user: scoped_user, leave_type:, calendar_year:, total_credited: 20)
      end
    end
    let!(:scoped_request) do
      FactoryBot.create(:leave_request, user: scoped_user, leave_type:, status: :approved,
        start_date: monday + 6.weeks, end_date: monday + 6.weeks)
    end

    before { catalyst_sign_in(scoped_user) }

    it "allows an update that keeps the request in scope" do
      patch catalyst_path(LeaveRequest, :update, scoped_request), params: {leave_request: {reason: "Updated while approved"}}

      expect(scoped_request.reload.reason).to eq("Updated while approved")
    end

    context "when the model lets the form set the status" do
      before do
        allow(Catalyst::Model.find_by(name: "LeaveRequest")).to receive(:additional_permitted_fields).and_return([:status])
      end

      it "allows a status change that stays in scope" do
        patch catalyst_path(LeaveRequest, :update, scoped_request), params: {leave_request: {status: "availed"}}

        expect(scoped_request.reload.status).to eq("availed")
      end

      it "rejects a status change that moves the request out of scope" do
        expect {
          patch catalyst_path(LeaveRequest, :update, scoped_request), params: {leave_request: {status: "pending"}}
        }.not_to change { scoped_request.reload.status }
      end
    end

    it "denies creates it cannot verify stay in scope" do
      leave_params = FactoryBot.attributes_for(:leave_request).merge(
        user_id: scoped_user.id, leave_type_id: leave_type.id,
        start_date: monday + 8.weeks, end_date: monday + 8.weeks
      )

      expect {
        post catalyst_path(LeaveRequest, :create), params: {leave_request: leave_params}
      }.not_to change(LeaveRequest, :count)
    end
  end

  describe "full access (scope: all)" do
    before { catalyst_sign_in(admin_user) }

    it "updates another user's record" do
      patch catalyst_path(LeaveRequest, :update, other_request), params: {leave_request: {reason: "Updated by admin"}}

      expect(response).to have_http_status(:found)
      expect(other_request.reload.reason).to eq("Updated by admin")
    end

    it "does not cancel another user's request, which display_if reserves for its owner" do
      expect(catalyst_run(other_request, :cancel)).not_to succeed
      expect(other_request.reload.status).to eq("pending")
    end

    it "destroys another user's record" do
      expect {
        delete catalyst_path(LeaveRequest, :destroy, other_request)
      }.to change(LeaveRequest, :count).by(-1)
    end
  end
end
