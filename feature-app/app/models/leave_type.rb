class LeaveType < ApplicationRecord
  has_paper_trail

  enum :status, {active: 0, disabled: 1}

  include Catalyst::Admin::LeaveType

  has_rich_text :description
  has_many :leave_requests, dependent: :restrict_with_error
  has_many :employee_leave_balances, dependent: :restrict_with_error

  validates :name, :status, presence: true
  validates :annual_quota, numericality: {greater_than: 0, less_than_or_equal_to: 365, only_integer: true},
    unless: :is_compensatory?, allow_nil: true
  validates :maximum_carry_forward_quota, presence: true,
    comparison: {less_than_or_equal_to: :annual_quota},
    numericality: {greater_than: 0, only_integer: true}, if: :is_carry_forward?
  validates :expiry_days, numericality: {greater_than: 0, only_integer: true}, if: :is_compensatory?

  validate :only_one_compensatory_leave_type, if: :is_compensatory?

  private

  def only_one_compensatory_leave_type
    existing = LeaveType.where(is_compensatory: true).where.not(id:)
    errors.add(:base, "Only one leave type can be marked as compensatory") if existing.exists?
  end
end
