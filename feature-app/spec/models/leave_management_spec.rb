require "rails_helper"

RSpec.describe "Leave management models" do
  include ActiveSupport::Testing::TimeHelpers

  # Seeds create a compensatory LeaveType and example requests/balances that
  # clash with the "only one compensatory leave type" validation and the
  # balance math asserted below.
  before { truncate_tables!(:leave_types, :constants) }

  describe LeaveType do
    it "requires a carry-forward quota no greater than the annual quota" do
      leave_type = FactoryBot.build(:leave_type, :carry_forward, annual_quota: 10, maximum_carry_forward_quota: 11)

      expect(leave_type).not_to be_valid
      expect(leave_type.errors[:maximum_carry_forward_quota]).to be_present
    end

    it "allows compensatory leave types without an annual quota" do
      leave_type = FactoryBot.build(:leave_type, :compensatory)

      expect(leave_type).to be_valid
    end

    it "allows only one compensatory leave type" do
      FactoryBot.create(:leave_type, :compensatory)
      leave_type = FactoryBot.build(:leave_type, :compensatory)

      expect(leave_type).not_to be_valid
      expect(leave_type.errors[:base]).to include("Only one leave type can be marked as compensatory")
    end
  end

  describe LeaveRequest do
    it "can be created from the factory with no arguments" do
      expect { FactoryBot.create(:leave_request) }.to change(LeaveRequest, :count).by(1)
    end

    it "keeps a balance the test set up itself" do
      balance = FactoryBot.create(:employee_leave_balance, total_credited: 5)

      FactoryBot.create(:leave_request, user: balance.user, leave_type: balance.leave_type)

      expect(EmployeeLeaveBalance.where(user: balance.user, leave_type: balance.leave_type).sole.total_credited).to eq(5)
    end

    it "sets the end date to the start date for single-day requests" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type)
      FactoryBot.create(:employee_leave_balance, user:, leave_type:)
      leave_request = FactoryBot.build(:leave_request, user:, leave_type:, end_date: nil)

      expect(leave_request).to be_valid
      expect(leave_request.end_date).to eq(leave_request.start_date)
    end

    it "requires a session for half-day requests" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type)
      FactoryBot.create(:employee_leave_balance, user:, leave_type:)
      leave_request = FactoryBot.build(:leave_request, :half_day, user:, leave_type:, day_session: nil)

      expect(leave_request).not_to be_valid
      expect(leave_request.errors[:day_session]).to be_present
    end

    it "requires multiple-day requests to cover more than one date" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type)
      FactoryBot.create(:employee_leave_balance, user:, leave_type:)
      start_date = Date.new(Date.current.year, 1, 1)
      start_date += 1.day while start_date.saturday? || start_date.sunday?
      leave_request = FactoryBot.build(:leave_request, user:, leave_type:,
        duration_type: :multiple_days, start_date:, end_date: start_date)

      expect(leave_request).not_to be_valid
      expect(leave_request.errors[:end_date]).to include("must be different from Start date for multiple days leave request")
    end

    it "rejects requests longer than 365 working days" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type)
      leave_request = FactoryBot.build(:leave_request, user:, leave_type:,
        duration_type: :multiple_days, start_date: Date.new(2026, 1, 1), end_date: Date.new(2027, 12, 31))

      expect(leave_request).not_to be_valid
      expect(leave_request.errors[:base].join).to match(/Maximum duration allowed is 365 days/)
    end

    it "assigns the signed-in user when creating a request without an applicant" do
      user = FactoryBot.create(:user)
      Current.user = user
      leave_type = FactoryBot.create(:leave_type)
      FactoryBot.create(:employee_leave_balance, user:, leave_type:)
      leave_request = FactoryBot.build(:leave_request, user: nil, leave_type:)

      expect(leave_request).to be_valid
      expect(leave_request.user).to eq(user)
    end

    it "marks approved requests as availed and overdue pending requests as expired" do
      travel_to(Date.new(2026, 6, 15)) do
        user = FactoryBot.create(:user)
        pending_user = FactoryBot.create(:user)
        leave_type = FactoryBot.create(:leave_type)
        balance = FactoryBot.create(:employee_leave_balance, user:, leave_type:, total_credited: 20)
        FactoryBot.create(:employee_leave_balance, user: pending_user, leave_type:, total_credited: 20)
        approved_today = FactoryBot.create(:leave_request, user:, leave_type:, start_date: Date.current,
          status: :approved)
        pending_today = FactoryBot.create(:leave_request, user: pending_user, leave_type:,
          start_date: Date.current,
          status: :pending)
        approved_future = FactoryBot.create(:leave_request, user:, leave_type:,
          start_date: Date.current + 1.day, status: :approved)
        pending_future = FactoryBot.create(:leave_request, user: pending_user, leave_type:,
          start_date: Date.current + 1.day, status: :pending)
        past_workday = Date.current - 1.day
        past_workday -= 1.day while past_workday.saturday? || past_workday.sunday?
        rejected_past = FactoryBot.create(:leave_request, user:, leave_type:,
          start_date: past_workday, status: :rejected)
        cancelled_past = FactoryBot.create(:leave_request, user:, leave_type:,
          start_date: past_workday, status: :cancelled)
        expect(balance.available_balance).to eq(18)

        LeaveRequest.auto_update_statuses!
        LeaveRequest.auto_update_statuses!

        expect(approved_today.reload).to be_availed
        expect(pending_today.reload).to be_expired
        expect(approved_future.reload).to be_approved
        expect(pending_future.reload).to be_pending
        expect(rejected_past.reload).to be_rejected
        expect(cancelled_past.reload).to be_cancelled
        expect(balance.reload.available_balance).to eq(18)
      end
    end
  end

  describe User do
    it "limits the user-only scope to the signed-in user" do
      user = FactoryBot.create(:user)
      FactoryBot.create(:user)
      Current.user = user

      expect(User.user_only).to contain_exactly(user)
    end
  end

  describe EmployeeLeaveBalance do
    it "restores available balance when an approved leave is rejected" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type)
      balance = FactoryBot.create(:employee_leave_balance, user:, leave_type:, total_credited: 10)
      start_date = Date.new(Date.current.year, 1, 1)
      start_date += 1.day while start_date.saturday? || start_date.sunday?
      leave_request = FactoryBot.create(:leave_request, user:, leave_type:, start_date:, status: :approved)

      expect(balance.reload.available_balance).to eq(9)

      leave_request.reject("Plans changed")

      expect(leave_request.reload).to be_rejected
      expect(balance.reload.used_leaves).to eq(0)
      expect(balance.available_balance).to eq(10)
    end

    it "prevents compensatory leave before the user earned usable credits" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type, :compensatory)
      earned_on = Date.current - 1.day
      start_date = earned_on - 1.day
      start_date -= 1.day while start_date.saturday? || start_date.sunday?
      FactoryBot.create(:compensatory_leave_credit, user:, status: :approved, earned_on:,
        expires_on: Date.current + 30.days, credit_value: 1.0)
      leave_request = FactoryBot.build(:leave_request, user:, leave_type:, start_date:)

      expect(leave_request).not_to be_valid
      expect(leave_request.errors[:base].join).to match(/before earning credits/)
    end

    it "rejects a request when the user has insufficient balance" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type)
      FactoryBot.create(:employee_leave_balance, user:, leave_type:, total_credited: 0)
      start_date = Date.new(Date.current.year, 1, 1)
      start_date += 1.day while start_date.saturday? || start_date.sunday?
      request = FactoryBot.build(:leave_request, user:, leave_type:, start_date:)

      expect(request).not_to be_valid
      expect(request.errors[:base].join).to match(/Insufficient leave balance/)
    end

    it "rejects overlapping requests but allows the date after the prior request is cancelled" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type)
      FactoryBot.create(:employee_leave_balance, user:, leave_type:, total_credited: 20)
      start_date = Date.new(Date.current.year, 1, 1)
      start_date += 1.day while start_date.saturday? || start_date.sunday?
      existing_request = FactoryBot.create(:leave_request, user:, leave_type:, start_date:)
      overlapping_request = FactoryBot.build(:leave_request, user:, leave_type:, start_date:)

      expect(overlapping_request).not_to be_valid
      expect(overlapping_request.errors[:base].join).to match(/Leave already applied/)

      existing_request.cancel

      expect(overlapping_request).to be_valid
    end

    it "does not count holidays as leave days or allow a request consisting only of holidays" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type)
      balance = FactoryBot.create(:employee_leave_balance, user:, leave_type:, total_credited: 10)
      start_date = Date.new(Date.current.year, 1, 1)
      start_date += 1.day while start_date.saturday? || start_date.sunday?
      holiday_date = start_date + 1.day
      holiday_date += 1.day while holiday_date.saturday? || holiday_date.sunday?
      end_date = holiday_date + 1.day
      end_date += 1.day while end_date.saturday? || end_date.sunday?
      holiday = FactoryBot.create(:holiday, date: holiday_date)

      holiday_only_request = FactoryBot.build(:leave_request, user:, leave_type:, start_date: holiday.date)
      expect(holiday_only_request).not_to be_valid
      expect(holiday_only_request.errors[:base]).to include("Leave days are holidays")

      leave_request = FactoryBot.create(:leave_request, user:, leave_type:, duration_type: :multiple_days,
        start_date:, end_date:, status: :approved)

      expect(leave_request.duration).to eq(2)
      expect(balance.reload.used_leaves).to eq(2)
      expect(balance.available_balance).to eq(8)
    end

    it "counts only leave days that fall within the balance's calendar year" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type)
      year = Date.current.year
      calendar_year = FactoryBot.create(:constant, :calendar_year, name: year.to_s)
      balance = FactoryBot.create(:employee_leave_balance, user:, leave_type:, calendar_year:,
        total_credited: 10)
      next_calendar_year = FactoryBot.create(:constant, :calendar_year, name: (year + 1).to_s)
      FactoryBot.create(:employee_leave_balance, user:, leave_type:, calendar_year: next_calendar_year,
        total_credited: 10)
      prior_workdays = (Date.new(year, 12, 24)..Date.new(year, 12, 31))
        .select { |date| !date.saturday? && !date.sunday? }
      start_date = prior_workdays[-2]
      end_date = Date.new(year + 1, 1, 3)
      FactoryBot.create(:leave_request, user:, leave_type:, duration_type: :multiple_days,
        start_date:, end_date:, status: :approved)

      expect(balance.used_leaves).to eq(2)
      expect(balance.available_balance).to eq(8)
    end

    it "removes expired compensatory credits from the credited and available balance" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type, :compensatory)
      balance = FactoryBot.create(:employee_leave_balance, user:, leave_type:, total_credited: 1)
      FactoryBot.create(:compensatory_leave_credit, user:, status: :approved,
        credit_value: 1, expires_on: Date.current + 1.day)

      expect(balance.reload.total_credited).to eq(1)
      expect(balance.available_balance).to eq(1)

      travel_to(Date.current + 2.days) do
        expect(balance.reload.total_credited).to eq(0)
        expect(balance.available_balance).to eq(0)
      end
    end

    it "subtracts approved leave requests from the credited balance" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type)
      balance = FactoryBot.create(:employee_leave_balance, user:, leave_type:, total_credited: 10)
      start_date = Date.current + 1.day
      start_date += 1.day while start_date.saturday? || start_date.sunday?
      FactoryBot.create(:leave_request, user:, leave_type:, start_date:, status: :approved)

      expect(balance.reload.used_leaves).to eq(1)
      expect(balance.available_balance).to eq(9)
    end
  end

  describe CompensatoryLeaveCredit do
    it "credits the balance from currently usable approved credits" do
      user = FactoryBot.create(:user)
      leave_type = FactoryBot.create(:leave_type, :compensatory)
      balance = FactoryBot.create(:employee_leave_balance, user:, leave_type:, total_credited: 0)
      credit = FactoryBot.create(:compensatory_leave_credit, user:, credit_value: 0.5)
      FactoryBot.create(:compensatory_leave_credit, user:, status: :approved, expires_on: 1.day.ago)
      FactoryBot.create(:compensatory_leave_credit, user:, status: :approved, earned_on: 1.day.from_now)

      credit.approve("Weekend support verified")

      expect(balance.reload.total_credited).to eq(0.5)
      expect(balance.available_balance).to eq(0.5)
    end

    it "lapses only approved credits whose expiry date has passed" do
      travel_to(Date.new(2026, 6, 15)) do
        user = FactoryBot.create(:user)
        expired_credit = FactoryBot.create(:compensatory_leave_credit, user:, status: :approved,
          expires_on: Date.current - 1.day)
        expires_today = FactoryBot.create(:compensatory_leave_credit, user:, status: :approved,
          expires_on: Date.current)
        expires_later = FactoryBot.create(:compensatory_leave_credit, user:, status: :approved,
          expires_on: Date.current + 1.day)
        no_expiry = FactoryBot.create(:compensatory_leave_credit, user:, status: :approved, expires_on: nil)
        rejected_credit = FactoryBot.create(:compensatory_leave_credit, user:, status: :rejected,
          expires_on: Date.current - 1.day)

        CompensatoryLeaveCredit.auto_update_statuses!

        expect(expired_credit.reload).to be_lapsed
        expect(expires_today.reload).to be_approved
        expect(expires_later.reload).to be_approved
        expect(no_expiry.reload).to be_approved
        expect(rejected_credit.reload).to be_rejected
      end
    end
  end
end
