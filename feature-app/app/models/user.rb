class User < ApplicationRecord
  has_paper_trail

  include Auth::User
  include CmAdmin::User

  belongs_to :cm_role
  has_many :otp_requests, dependent: :destroy
  has_many :api_tokens, dependent: :destroy
  has_many :user_pat_tokens, -> { where(token_type: :pat) }, class_name: "ApiToken", foreign_key: "user_id", dependent: :destroy, inverse_of: :user
  has_many :leave_requests, dependent: :destroy
  has_many :employee_leave_balances, dependent: :destroy
  has_many :compensatory_leave_credits, dependent: :destroy
  has_many :blog_posts, dependent: :destroy

  validate :password_match, if: -> { password.present? }
  validate :password_complexity, if: -> { password.present? }

  delegate :name, to: :cm_role, prefix: true, allow_nil: true

  # Example scopes for table widget
  scope :recent, -> { where("created_at >= ?", 30.days.ago) }
  scope :with_role, -> { joins(:cm_role) }
  scope :admin_role, -> { joins(:cm_role).where(cm_roles: {name: "Admin"}) }
  scope :user_only, -> { where(id: Current.user&.id) }

  def full_name
    "#{first_name} #{last_name}"
  end

  def permission_with_scope?(model_name:, action_name:, scope_name:)
    return false unless cm_role.present?

    cm_role.cm_permissions.exists?(ar_model_name: model_name, action_name:, scope_name:)
  end

  def has_permission?(model_name, action_name)
    return false unless cm_role.present?

    cm_role.cm_permissions.exists?(ar_model_name: model_name, action_name:)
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
    button_link = if ::CmAdmin.config.auth_method == :password
      "#{Rails.application.credentials[:be_url]}/users/password/edit?reset_password_token=#{reset_password_token}"
    else
      "#{Rails.application.credentials[:be_url]}/cm_admin/users/#{id}"
    end
    body = <<~HTML
      <p>Hi,</p>
      <p>Feature App has invited you to collaborate with them on their Portal. Use the button below to get started:</p>
    HTML
    CmAdmin.send_email(
      to: email,
      subject: "Invitation to Feature App",
      body:,
      button_text: "View Account",
      button_link:
    )
  end

  def self.chart_data(scope = nil)
    scope ||= all
    scope.group_by_month(:created_at, format: "%B %Y").count
  end

  def self.summary_data_two(scope = nil)
    scope ||= all
    ModelSummaryService.new(self, scope).summary[:new_this_week]
  end

  def self.summary_data(scope = nil)
    scope ||= all
    ModelSummaryService.new(self, scope).summary[:new_this_month]
  end

  def cm_display_name
    full_name
  end
end
