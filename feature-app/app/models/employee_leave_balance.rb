class EmployeeLeaveBalance < ApplicationRecord
  has_paper_trail

  include Catalyst::Admin::EmployeeLeaveBalance

  belongs_to :user
  belongs_to :leave_type
  belongs_to :calendar_year, class_name: "Constant", optional: true

  validates :total_credited, numericality: {greater_than_or_equal_to: 0}
  validates :user_id, uniqueness: {scope: %i[leave_type_id calendar_year_id]}

  scope :user_only, -> { where(user_id: Current.user&.id) }

  delegate :name, to: :leave_type, prefix: true, allow_nil: true
  delegate :name, to: :calendar_year, prefix: true, allow_nil: true
  delegate :full_name, to: :user, prefix: true, allow_nil: true

  def total_credited
    return self[:total_credited].to_f unless user && leave_type&.is_compensatory?

    user.compensatory_leave_credits.usable.sum(:credit_value).to_f
  end

  def used_leaves
    return 0 unless user && leave_type_id

    year = calendar_year&.name&.to_i || Date.current.year
    range_start = Date.new(year, 1, 1)
    range_end = Date.new(year, 12, 31)
    user.leave_requests.approved_or_availed.where(leave_type_id:)
      .where("start_date <= ? AND end_date >= ?", range_end, range_start)
      .sum { |leave_request| leave_request.duration_in_range(range_start, range_end) }
  end

  def available_balance
    [total_credited - used_leaves, 0].max
  end
end
