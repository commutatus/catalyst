# spec/system/calendar_view_spec.rb
require "rails_helper"

RSpec.describe "Calendar view", type: :system do
  include Warden::Test::Helpers
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:month) { Date.current.strftime("%Y-%m") }
  let!(:leave_request) { FactoryBot.create(:leave_request, user:) }

  # A Monday, so the leave days are working days whatever day the suite runs
  around { |example| travel_to(Date.new(2026, 6, 15)) { example.run } }

  before do
    login_as(user)
    leave_request.update!(start_date: Date.current, end_date: Date.current)
  end

  it "labels the chip from the card_title column" do
    visit "/catalyst/leave_requests?view_type=calendar&month=#{month}"

    within(".ct-calendar__event", match: :first) do
      expect(page).to have_text(leave_request.user_full_name)
    end
  end

  it "rejects a second card_title column" do
    model = Class.new(ApplicationRecord) do
      self.table_name = "leave_requests"

      # rubocop:disable Catalyst/ColumnConstraints -- deliberately violates card_title to test the runtime error
      catalyst do
        actions only: %i[index]
        index view_type: :calendar do
          calendar_view date_field: :start_date, color_by: :status
          column :user_full_name, card_title: true
          column :reason, card_title: true
        end
      end
      # rubocop:enable Catalyst/ColumnConstraints
    end
    stub_const("CalendarTestLeaveRequest", model)

    expect { Catalyst.initialize_pending_model(model) }
      .to raise_error(/Only one column can be card title/)
  ensure
    Catalyst::Model.delete_entity("CalendarTestLeaveRequest")
  end

  it "colours the chip with the calendar_view column's badge_class" do
    visit "/catalyst/leave_requests?view_type=calendar&month=#{month}"

    expect(page).to have_css(
      ".ct-calendar__event.ct-badge-yellow[href$='/leave_requests/#{leave_request.id}']", count: 1
    )
  end

  it "falls back to a gray chip when the colour column has no badge_class" do
    helper = Object.new.extend(Catalyst::ViewHelpers::CalendarHelper)
    def helper.ct_path(*) = "/catalyst/leave_requests/1"
    def helper.ct_path?(*) = true
    calendar = {date_field: :start_date, color_by: :status, title: :user_full_name, badge_class: nil}

    event = helper.calendar_events([leave_request], calendar).sole

    expect(event.badge_class).to eq("ct-badge-gray")
  end

  it "shows a single-day request's chip only on its start date" do
    visit "/catalyst/leave_requests?view_type=calendar&month=#{month}"

    expect(page).to have_css(
      ".ct-calendar__event[href$='/leave_requests/#{leave_request.id}']", count: 1
    )
  end

  it "stretches a multi-day request across its days as a bar" do
    leave_request.update!(duration_type: :multiple_days, start_date: Date.current, end_date: Date.current + 2.days)
    visit "/catalyst/leave_requests?view_type=calendar&month=#{month}"

    expect(page).to have_css(
      ".ct-calendar__bar[href$='/leave_requests/#{leave_request.id}']", minimum: 1
    )
  end
end
