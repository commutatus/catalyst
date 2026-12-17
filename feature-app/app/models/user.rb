class User < ApplicationRecord
  has_paper_trail

  include Auth::User
  include Catalyst::Admin::User

  belongs_to :ct_role, class_name: "Catalyst::Role"
  has_many :otp_requests, dependent: :destroy, class_name: "Catalyst::OtpRequest"
  has_many :api_tokens, dependent: :destroy, class_name: "Catalyst::ApiToken"
  has_many :user_pat_tokens, -> { where(token_type: :pat) }, class_name: "Catalyst::ApiToken", foreign_key: "user_id", dependent: :destroy, inverse_of: :user
  has_many :leave_requests, dependent: :destroy
  has_many :employee_leave_balances, dependent: :destroy
  has_many :compensatory_leave_credits, dependent: :destroy
  has_many :blog_posts, dependent: :destroy
  has_one :profile, dependent: :destroy, inverse_of: :user
  has_many :task_assignments, dependent: :destroy, inverse_of: :user
  has_many :tasks, through: :task_assignments

  scope :task_assignment_options, ->(**) { order(:first_name, :last_name) }

  validate :password_match, if: -> { password.present? }
  validate :password_complexity, if: -> { password.present? }

  delegate :name, to: :ct_role, prefix: true, allow_nil: true

  # Example scopes for table widget
  scope :recent, -> { where("created_at >= ?", 30.days.ago) }
  scope :with_role, -> { joins(:ct_role) }
  scope :admin_role, -> { joins(:ct_role).where(ct_roles: {name: "Admin"}) }
  scope :user_only, -> { where(id: Current.user&.id) }

  def full_name
    "#{first_name} #{last_name}"
  end

  def permission_with_scope?(model_name:, action_name:, scope_name:)
    return false unless ct_role.present?

    ct_role.ct_permissions.exists?(ar_model_name: model_name, action_name:, scope_name:)
  end

  def has_permission?(model_name, action_name)
    return false unless ct_role.present?

    ct_role.ct_permissions.exists?(ar_model_name: model_name, action_name:)
  end

  def total_leaves_for_year(leave_type_id, year)
    leave_type = LeaveType.find_by(id: leave_type_id)
    return 0 if leave_type.blank?
    return compensatory_leave_credits.usable.sum(:credit_value).to_f if leave_type.is_compensatory?

    calendar_year = Constant.find_by(name: year.to_s, constant_type: :calendar_year)
    return 0 if calendar_year.blank?

    employee_leave_balances.where(leave_type_id:, calendar_year_id: calendar_year.id)
      .sum(:total_credited).to_f
  end

  def used_leaves_for_year(leave_type_id, year)
    range_start = Date.new(year, 1, 1)
    range_end = Date.new(year, 12, 31)
    leave_requests.approved_or_availed.where(leave_type_id:)
      .where("start_date <= ? AND end_date >= ?", range_end, range_start)
      .sum { |leave_request| leave_request.duration_in_range(range_start, range_end) }
  end

  def available_leaves_for_year(leave_type_id, year)
    return 0 if leave_type_id.blank?

    total_leaves_for_year(leave_type_id, year).to_f - used_leaves_for_year(leave_type_id, year).to_f
  end

  def send_user_invite
    update_columns(reset_password_token: Devise.friendly_token(20), reset_password_sent_at: Time.current)
    button_link = if ::Catalyst.config.auth_method == :password
      "#{Rails.application.credentials[:be_url]}/users/password/edit?reset_password_token=#{reset_password_token}"
    else
      "#{Rails.application.credentials[:be_url]}/catalyst/users/#{id}"
    end
    body = <<~HTML
      <p>Hi,</p>
      <p>Feature App has invited you to collaborate with them on their Portal. Use the button below to get started:</p>
    HTML
    Catalyst.send_email(
      to: email,
      subject: "Invitation to Feature App",
      body:,
      button_text: "View Account",
      button_link:
    )
  end

  def self.chart_data(scope = nil, _filters = {})
    scope ||= all
    scope.group_by_month(:created_at, format: "%B %Y").count
  end

  def self.recent_signup_share(scope)
    total = scope.count
    return if total.zero?

    {"Recent" => (scope.where(created_at: 30.days.ago..).count * 100.0 / total).round}
  end

  def self.recent_activity(records, _filters = {}, _sort = {})
    records.order(updated_at: :desc)
  end

  def self.summary_data_two(scope = nil, _filters = {})
    scope ||= all
    ModelSummaryService.new(self, scope).summary[:new_this_week]
  end

  def self.summary_data(scope = nil, _filters = {})
    scope ||= all
    ModelSummaryService.new(self, scope).summary[:new_this_month]
  end

  PROFILE_FIELDS = %i[first_name last_name email ct_role_id].freeze

  def profile_completeness
    {"Profile" => (PROFILE_FIELDS.count { |field| self[field].present? } * 100.0 / PROFILE_FIELDS.size).round}
  end

  def leave_usage
    balances = employee_leave_balances.to_a
    return if balances.empty?

    [
      {name: "Used", data: balances.to_h { |balance| [balance.leave_type_name, balance.used_leaves.to_f] }},
      {name: "Available", data: balances.to_h { |balance| [balance.leave_type_name, balance.available_balance.to_f] }}
    ]
  end

  def ct_display_name
    full_name
  end
end
