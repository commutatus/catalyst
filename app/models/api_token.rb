class ApiToken < ApplicationRecord
  enum :status, %i[live expired]
  enum :token_type, %i[access refresh pat]

  include CmAdmin::ApiToken

  belongs_to :user

  scope :user_only, -> { where(user_id: Current.user&.id) }
  scope :overdue, -> { live.where.not(expires_at: nil).where(expires_at: ...Time.current) }

  validates :token, presence: true
  validates :token_type, presence: true
  validates :name, presence: true
  validates :name, length: { maximum: 100 }

  before_validation :generate_token, :set_expires_at, on: :create
  before_save :sync_status_with_expiry

  delegate :full_name, to: :user, prefix: true

  def token_type_display
    pat? ? "PAT" : token_type.to_s.titleize
  end

  def cm_display_name
    "[#{id}] #{name}"
  end

  def status
    expired_by_time? ? 'expired' : super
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

  def self.verify!(token, token_type: 'access')
    secret_token = Rails.application.credentials.dig(:auth, :"#{token_type}_token_secret")
    data = JWT.decode(token, secret_token).first.with_indifferent_access
    raise StandardError, "Invalid token" unless data.key?(:user_id)

    return if data[:user_id].zero?

    token_record = ApiToken.live
                           .where(expires_at: [nil, Time.current..])
                           .find_by(token:, user_id: data[:user_id])
    raise StandardError, 'Token not found' unless token_record

    token_record
  end

  private

  def expired_by_time?
    expires_at.present? && expires_at.past?
  end

  def sync_status_with_expiry
    if expired_by_time?
      self.status = :expired
    elsif persisted? && will_save_change_to_expires_at? && self[:status] == 'expired'
      self.status = :live
    end
  end

  def generate_token
    new_token = case token_type
                when "access", "refresh"
                  generate_jwt_token
                else
                  SecureRandom.hex(32)
                end
    self.token ||= new_token
  end

  def generate_jwt_token
    exp = token_type == "access" ? 2.hours.from_now.to_i : 6.months.from_now.to_i
    payload = {
      user_id: user_id,
      token_type: token_type,
      iat: Time.current.to_i,
      exp: exp,
      jti: SecureRandom.hex(8)
    }

    secret_token = Rails.application.credentials.dig(:auth, :"#{token_type}_token_secret")
    JWT.encode(payload, secret_token)
  end

  def set_expires_at
    self.expires_at ||= token_type == "refresh" ? 6.months.from_now : 2.hours.from_now
  end
end
