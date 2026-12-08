class CompensatoryLeaveCredit < ApplicationRecord
  has_paper_trail

  enum :status, {pending: 0, approved: 1, rejected: 2, lapsed: 3}

  include Catalyst::Admin::CompensatoryLeaveCredit

  belongs_to :user

  validates :earned_on, :reason, :credit_value, presence: true
  validates :credit_value, inclusion: {in: [0.5, 1.0]}

  before_validation :set_user, on: :create
  after_commit :update_status_change_log, if: -> { saved_change_to_status? }

  store_accessor :status_change_log, *statuses.keys.flat_map { |value| ["#{value}_at", "#{value}_by"] },
    :approval_comment, :rejection_comment

  delegate :full_name, to: :user, prefix: true, allow_nil: true

  statuses.each_key do |value|
    define_method(:"#{value}_by_name") do
      User.find_by(id: public_send(:"#{value}_by"))&.full_name
    end
  end

  scope :all_records, -> { all }
  scope :user_only, -> { where(user_id: Current.user&.id) }
  scope :usable, -> { approved.where("earned_on <= ? AND (expires_on >= ? OR expires_on IS NULL)", Date.current, Date.current) }

  def approve(comment)
    update!(status: :approved, approval_comment: comment)
    update_user_leave_balance
  end

  def reject(comment)
    update!(status: :rejected, rejection_comment: comment)
  end

  def self.auto_update_statuses!
    approved.where("expires_on < ?", Date.current).find_each do |credit|
      credit.update!(status: :lapsed)
    end
  end

  private

  def set_user
    self.user_id ||= Current.user&.id
  end

  def update_user_leave_balance
    return unless user.present? && approved?

    calendar_year = Constant.find_by(name: Date.current.year.to_s, constant_type: :calendar_year)
    leave_type = LeaveType.find_by(is_compensatory: true)
    return unless calendar_year && leave_type

    balance = user.employee_leave_balances.find_or_create_by!(
      leave_type:, calendar_year:
    )
    total_credits = user.compensatory_leave_credits.usable.sum(:credit_value).to_f
    balance.update!(total_credited: total_credits)
  end

  def update_status_change_log
    update!("#{status}_at" => Time.current, "#{status}_by" => Current.user&.id)
  end
end
