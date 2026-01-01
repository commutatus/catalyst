class User < ApplicationRecord
  has_paper_trail

  extend Devise::Models
  include Auth::User
  include CmAdmin::User

  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :cm_admin_authenticatable

  before_save :assign_random_password, if: -> { encrypted_password.blank? && password.blank? }

  belongs_to :cm_role
  has_many :otp_requests, dependent: :destroy
  has_many :api_tokens, dependent: :destroy

  validate :password_match, if: -> { password.present? }
  validate :password_complexity, if: -> { password.present? }

  delegate :name, to: :cm_role, prefix: true, allow_nil: true

  # Example scopes for table widget
  scope :recent, -> { where('created_at >= ?', 30.days.ago) }
  scope :with_role, -> { joins(:cm_role) }

  def full_name
    "#{first_name} #{last_name}"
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
      subject: 'Invitation to Feature App',
      body:,
      button_text: 'View Account',
      button_link:
    )
  end

  def remember_me
    true
  end

  def self.chart_data(scope = nil)
    scope ||= all
    scope.group_by_month(:created_at, format: '%B %Y').count
  end

  def self.summary_data_two(scope = nil)
    scope ||= all
    ModelSummaryService.new(self, scope).summary[:new_this_week]
  end

  def self.summary_data(scope = nil)
    scope ||= all
    ModelSummaryService.new(self, scope).summary[:new_this_month]
  end

  protected

  def password_required?
    false
  end

  def password_match?
    false
  end

  def assign_random_password
    generated_password = Devise.friendly_token.first(12)
    self.password = generated_password
    self.password_confirmation = generated_password
  end

  private

  def password_match
    errors.add(:base, 'Passwords do not match') unless password == password_confirmation
  end

  def password_complexity
    errors.add(:password, "must contain at least one lowercase letter") unless password =~ /[a-z]/
    errors.add(:password, "must contain at least one uppercase letter") unless password =~ /[A-Z]/
    errors.add(:password, "must contain at least one digit") unless password =~ /\d/
    errors.add(:password, "must contain at least one special character") unless password =~ /[^A-Za-z0-9]/
  end
end
