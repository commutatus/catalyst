class User < ApplicationRecord
  has_paper_trail

  extend Devise::Models
  include Auth::User
  include CmAdmin::User

  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :cm_admin_authenticatable

  before_save :assign_random_password, if: lambda { encrypted_password.blank? && password.blank? }

  belongs_to :cm_role
  has_many :otp_requests, dependent: :destroy
  has_many :api_tokens, dependent: :destroy

  delegate :name, to: :cm_role, prefix: true, allow_nil: true
  
  # Example scopes for table widget
  scope :recent, -> { where('created_at >= ?', 30.days.ago) }
  scope :with_role, -> { joins(:cm_role) }

  def full_name
    "#{first_name} #{last_name}"
  end

  def send_user_invite
    User::InviteToPortalJob.perform_later(id)
  end

  def remember_me
    true
  end

  def self.chart_data(scope = nil)
    scope ||= self.all
    scope.group_by_month(:created_at, format: '%B %Y').count
  end

  def self.summary_data_two(scope = nil)
    scope ||= self.all
    ModelSummaryService.new(self, scope).summary[:new_this_week]
  end
  
  def self.summary_data(scope = nil)
    scope ||= self.all
    ModelSummaryService.new(self, scope).summary[:new_this_month]
  end

  protected

  def password_required?
    return false if CmAdmin.config.auth_method == :otp

    true
  end

  def assign_random_password
    generated_password = Devise.friendly_token.first(12)
    self.password = generated_password
    self.password_confirmation = generated_password
  end
end
