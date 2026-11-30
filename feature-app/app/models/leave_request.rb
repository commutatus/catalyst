class LeaveRequest < ApplicationRecord
  has_paper_trail

  enum :status, {pending: 0, approved: 1, rejected: 2, cancelled: 3, availed: 4, expired: 5}
  enum :duration_type, {one_day: 0, half_day: 1, multiple_days: 2}
  enum :day_session, {first_half: 0, second_half: 1}

  TERMINAL_STATUSES = %i[cancelled rejected expired].freeze

  include Catalyst::Admin::LeaveRequest

  belongs_to :leave_type
  belongs_to :user

  validates :start_date, :end_date, :duration_type, :reason, presence: true
  validates :day_session, presence: true, if: :half_day?
  validates :end_date, comparison: {greater_than_or_equal_to: :start_date}
  validate :validate_already_applied_for_date_range
  validate :validate_leave_day_if_holiday
  validate :validate_compensatory_leave_earned_date
  validate :validate_max_duration
  validate :validate_multiple_days_dates
  validate :validate_duration_with_available_leave, on: :create

  before_validation :set_end_date_for_single_day, :set_user
  after_commit :update_status_change_log, if: -> { saved_change_to_status? }

  store_accessor :status_change_log, *statuses.keys.flat_map { |value| ["#{value}_at", "#{value}_by"] },
    :approval_comment, :rejection_comment

  delegate :name, to: :leave_type, prefix: true, allow_nil: true
  delegate :full_name, to: :user, prefix: true, allow_nil: true

  scope :user_only, -> { where(user_id: Current.user&.id) }
  scope :approved_or_availed, -> { where(status: %i[approved availed]) }
  scope :all_approved_leaves, lambda {
    next all if Current.user.blank?

    current_user_id = Current.user&.id

    own_requests = where(user_id: current_user_id)
    other_approved_requests = approved.where.not(user_id: current_user_id)
    from(own_requests.or(other_approved_requests), :leave_requests)
  }
  scope :currently_on_leave, lambda { |option, _condition = nil|
    (option.to_s == "true") ? approved_or_availed.where("start_date <= :date AND end_date >= :date", date: Date.current) : all
  }

  statuses.each_key do |value|
    define_method(:"#{value}_by_name") do
      User.find_by(id: public_send(:"#{value}_by"))&.full_name
    end
  end

  def duration
    return 0 unless start_date && end_date

    working_days = count_working_days(start_date, end_date)
    (half_day? && working_days.positive?) ? 0.5 : working_days
  end

  def duration_in_range(range_start, range_end)
    return 0 unless start_date && end_date

    effective_start = [start_date, range_start].max
    effective_end = [end_date, range_end].min
    return 0 if effective_start > effective_end

    working_days = count_working_days(effective_start, effective_end)
    (half_day? && working_days.positive?) ? 0.5 : working_days
  end

  def approve(comment)
    update!(status: :approved, approval_comment: comment)
  end

  def reject(comment)
    update!(status: :rejected, rejection_comment: comment)
  end

  def cancel
    update!(status: :cancelled)
  end

  def can_cancel?
    (pending? || approved?) && user_id == Current.user&.id && start_date > Date.current
  end

  def self.auto_update_statuses!
    approved.where("start_date <= ?", Date.current).find_each do |leave_request|
      leave_request.update!(status: :availed)
    end

    pending.where("start_date <= ?", Date.current).find_each do |leave_request|
      leave_request.update!(status: :expired)
    end
  end

  private

  def set_end_date_for_single_day
    self.end_date = start_date if one_day? || half_day?
  end

  def set_user
    self.user_id ||= Current.user&.id
  end

  def count_working_days(range_start, range_end)
    holiday_dates = Holiday.where(date: range_start..range_end).pluck(:date)
    (range_start..range_end).count do |date|
      !date.saturday? && !date.sunday? && !holiday_dates.include?(date)
    end
  end

  def validate_leave_day_if_holiday
    return unless duration.zero?

    errors.add(:base, "Leave days are holidays")
  end

  def validate_compensatory_leave_earned_date
    return unless leave_type&.is_compensatory? && start_date.present? && user.present?

    earliest_earned_date = user.compensatory_leave_credits.usable.minimum(:earned_on)
    return unless earliest_earned_date.present? && start_date < earliest_earned_date

    errors.add(:base,
      "Cannot apply for compensatory leave before earning credits. Credits earned on: #{earliest_earned_date.strftime("%d %b, %Y")}")
  end

  def validate_max_duration
    errors.add(:base, "Maximum duration allowed is 365 days") if duration > 365
  end

  def validate_multiple_days_dates
    return unless multiple_days? && start_date.present? && end_date.present? && start_date == end_date

    errors.add(:end_date, "must be different from Start date for multiple days leave request")
  end

  def validate_duration_with_available_leave
    return unless user && leave_type_id.present? && start_date.present? && end_date.present?

    (start_date.year..end_date.year).each do |year|
      year_start = Date.new(year, 1, 1)
      year_end = Date.new(year, 12, 31)
      year_duration = duration_in_range(year_start, year_end)
      next if year_duration <= 0

      available = user.available_leaves_for_year(leave_type_id, year)
      next if year_duration <= available

      errors.add(:base, "Insufficient leave balance for #{year}. Required: #{year_duration} days, Available: #{available} days")
    end
  end

  def validate_already_applied_for_date_range
    return unless user_id.present? && start_date.present? && end_date.present?

    overlapping_leaves = LeaveRequest.where(user_id:).where.not(id:)
      .where.not(status: TERMINAL_STATUSES)
      .where("start_date <= ? AND end_date >= ?", end_date, start_date)
    return if overlapping_leaves.empty?

    (start_date..end_date).each do |date|
      if overlapping_leaves.any? { |leave| date.between?(leave.start_date, leave.end_date) }
        errors.add(:base, "Leave already applied for this date: #{date.strftime("%d %b, %Y")}")
      end
    end
  end

  def update_status_change_log
    update!("#{status}_at" => Time.current, "#{status}_by" => Current.user&.id)
  end
end
