class Catalyst::ApiToken < ApplicationRecord
  self.table_name = "api_tokens"

  has_paper_trail

  enum :token_type, %i[access refresh pat]

  include Catalyst::Admin::ApiToken

  belongs_to :user, class_name: Catalyst.config.user_class.to_s

  scope :user_only, -> { where(user_id: Current.user&.id) }
  scope :live, -> { where(expires_at: [nil, Time.current..]) }
  scope :expired, -> { where(expires_at: ...Time.current) }

  validates :token, presence: true
  validates :token_type, presence: true
  validates :name, presence: true
  validates :name, length: {maximum: 100}

  before_validation :generate_token, :set_expires_at, on: :create

  delegate :full_name, to: :user, prefix: true

  def token_type_display
    pat? ? "PAT" : token_type.to_s.titleize
  end

  def ct_display_name
    "[#{id}] #{name}"
  end

  def live?
    expires_at.nil? || expires_at.future?
  end

  def expired?
    !live?
  end

  def status
    live? ? "live" : "expired"
  end

  def self.find_live_pat(token)
    where(token_type: :pat)
      .where("expires_at IS NULL OR expires_at > ?", Time.current)
      .find_by(token:)
  end

  def self.verify!(token, token_type: "access")
    secret_token = Rails.application.credentials.dig(:auth, :"#{token_type}_token_secret")
    data = JWT.decode(token, secret_token).first.with_indifferent_access
    raise StandardError, "Invalid token" unless data.key?(:user_id)

    return if data[:user_id].zero?

    token_record = Catalyst::ApiToken.live.find_by(token:, user_id: data[:user_id])
    raise StandardError, "Token not found" unless token_record

    token_record
  end

  private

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
    exp = (token_type == "access") ? 2.hours.from_now.to_i : 6.months.from_now.to_i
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
    self.expires_at ||= (token_type == "refresh") ? 6.months.from_now : 2.hours.from_now
  end
end
