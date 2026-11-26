require "rails_helper"

RSpec.describe "Leave Management", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:applicant) { FactoryBot.create(:user, first_name: "Taylor", last_name: "Morgan") }
  let!(:leave_type) { FactoryBot.create(:leave_type, name: "Annual Leave") }

  before do
    login_as(user)
  end

  describe "leave requests" do
    let!(:balance) { FactoryBot.create(:employee_leave_balance, user: applicant, leave_type:, total_credited: 20) }
    let!(:leave_request) do
      FactoryBot.create(:leave_request, user: applicant, leave_type:, reason: "Family appointment")
    end

    it "lists requests with applicant, leave type, duration, and status" do
      visit "/cm_admin/leave_requests"

      expect(page).to have_content("Leave Requests")
      expect(page).to have_content(applicant.full_name)
      expect(page).to have_content(leave_type.name)
      expect(page).to have_content("PENDING")
    end

    it "shows request details and status actions" do
      visit "/cm_admin/leave_requests/#{leave_request.id}"

      expect(page).to have_content("Leave Request details")
      expect(page).to have_content("Family appointment")
      expect(page).to have_content("Approve")
      expect(page).to have_content("Reject")
    end

    it "renders the request history" do
      visit "/cm_admin/leave_requests/#{leave_request.id}/history"

      expect(page).to have_content("created")
      expect(page).to have_content("Leave Request")
    end

    it "records approval and its comment" do
      leave_request.approve("Coverage confirmed")

      expect(leave_request.reload).to have_attributes(
        status: "approved",
        approval_comment: "Coverage confirmed"
      )
    end
  end

  describe "leave types" do
    it "lists leave types and provides status actions" do
      visit "/cm_admin/leave_types"

      expect(page).to have_content("Leave Types")
      expect(page).to have_content(leave_type.name)
      expect(page).to have_content("ACTIVE")
    end

    it "creates a leave type from the admin form" do
      visit "/cm_admin/leave_types/new"

      fill_in "leave_type_name", with: "Personal Leave"
      fill_in "leave_type_annual_quota", with: 12
      fill_in "leave_type_apply_before_days", with: 3
      click_button "Submit"

      expect(page).to have_content("Personal Leave")
      expect(LeaveType.find_by!(name: "Personal Leave").annual_quota).to eq(12)
    end

    it "reveals and requires the carry-forward quota when enabled" do
      visit "/cm_admin/leave_types/new"

      quota_field = find('input[name="leave_type[maximum_carry_forward_quota]"]', visible: false)
      expect([nil, "false"]).to include(quota_field["required"])
      expect(page).not_to have_field("leave_type_maximum_carry_forward_quota")

      check "leave_type_is_carry_forward"

      expect(page).to have_field("leave_type_maximum_carry_forward_quota")
      expect(find('input[name="leave_type[maximum_carry_forward_quota]"]')["required"]).to eq("true")
    end
  end

  describe "user-owned leave balances" do
    let!(:balance) do
      FactoryBot.create(:employee_leave_balance, user: applicant, leave_type:, total_credited: 15)
    end

    it "shows leave balances from the user profile" do
      visit "/cm_admin/users/#{applicant.id}"

      expect(page).to have_content(applicant.full_name)
      expect(page).to have_content("Leave Balances")
      expect(balance.available_balance).to eq(15)
    end
  end

  describe "employee role access" do
    before do
      truncate_tables!(:ct_roles)
    end

    let(:employee_role) { FactoryBot.create(:cm_role, name: "Employee") }
    let(:employee_user) { FactoryBot.create(:user, first_name: "Taylor", last_name: "Morgan", cm_role: employee_role) }

    let!(:own_balance) { FactoryBot.create(:employee_leave_balance, user: employee_user, leave_type:, total_credited: 20) }
    let!(:own_request) do
      FactoryBot.create(:leave_request, user: employee_user, leave_type:, reason: "My leave")
    end
    let!(:other_user) { FactoryBot.create(:user, first_name: "Jordan", last_name: "Lee") }
    let!(:other_balance) do
      FactoryBot.create(:employee_leave_balance, user: other_user, leave_type:, total_credited: 20)
    end
    let!(:other_request) do
      expect(other_user.available_leaves_for_year(leave_type.id, Date.current.year)).to eq(20)
      FactoryBot.create(:leave_request, user: other_user, leave_type:, reason: "Other leave")
    end

    before do
      employee_role.cm_permissions.create!(
        ar_model_name: "LeaveRequest", action_name: "index", scope_name: "user_only"
      )
      login_as(employee_user)
    end

    it "limits leave requests to the signed-in user" do
      visit "/cm_admin/leave_requests"

      expect(page).to have_content(employee_user.full_name)
      expect(page).not_to have_content(other_user.full_name)
      expect(own_request).to be_persisted
      expect(other_request).to be_persisted
    end
  end

  describe "leave balances" do
    let!(:balance) do
      FactoryBot.create(:employee_leave_balance, user: applicant, leave_type:, total_credited: 15)
    end

    it "shows credited, used, and available leave" do
      visit "/cm_admin/employee_leave_balances"

      expect(page).to have_content(applicant.full_name)
      expect(page).to have_content(leave_type.name)
      expect(page).to have_content("15.0")
      expect(page).to have_content(balance.available_balance.to_s)
    end
  end

  describe "compensatory leave credits" do
    let!(:credit) do
      FactoryBot.create(:compensatory_leave_credit, user: applicant, reason: "Weekend release support")
    end

    it "lists credits with their status" do
      visit "/cm_admin/compensatory_leave_credits"

      expect(page).to have_content("Compensatory Leave Credits")
      expect(page).to have_content(applicant.full_name)
      expect(page).to have_content("PENDING")
    end

    it "supports approval with a comment" do
      credit.approve("Eligible weekend work")

      expect(credit.reload).to have_attributes(
        status: "approved",
        approval_comment: "Eligible weekend work"
      )
    end
  end

  describe "holidays" do
    let!(:holiday) { FactoryBot.create(:holiday, name: "Company Day") }

    it "lists holiday dates in the admin" do
      visit "/cm_admin/holidays"

      expect(page).to have_content("Holidays")
      expect(page).to have_content(holiday.name)
    end
  end
end
