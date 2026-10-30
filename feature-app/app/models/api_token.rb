class ApiToken < ApplicationRecord
  has_paper_trail

  include CmAdmin::ApiToken

  belongs_to :user

  enum :status, %i[live expired]
  enum :token_type, %i[access refresh pat]

  validates :token, presence: true
  validates :token_type, presence: true
  validates :name, presence: true
  validates :name, length: {maximum: 100}

  before_validation :generate_token, on: :create
  before_save :sync_status_with_expiry

  delegate :full_name, to: :user, prefix: true

  scope :user_only, -> { where(user_id: Current.user&.id) }
  scope :overdue, -> { live.where.not(expires_at: nil).where(expires_at: ...Time.current) }

  def token_type_display
    pat? ? "PAT" : token_type.to_s.titleize
  end

  def cm_display_name
    "[#{id}] #{name}"
  end

  def status
    expired_by_time? ? "expired" : super
  end

  def expired?
    super || expired_by_time?
  end

  def live?
    super && !expired_by_time?
  end

  def self.expire_overdue!
    overdue.update_all(status: :expired, updated_at: Time.current)
  end

  private

  def expired_by_time?
    expires_at.present? && expires_at.past?
  end

  def sync_status_with_expiry
    if expired_by_time?
      self.status = :expired
    elsif persisted? && will_save_change_to_expires_at? && self[:status] == "expired"
      self.status = :live
    end
  end

  def generate_token
    self.token ||= SecureRandom.hex(32)
  end
end
