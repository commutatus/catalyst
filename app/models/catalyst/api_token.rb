class Catalyst::ApiToken < ApplicationRecord
  self.table_name = "api_tokens"

  JWT_ALGORITHM = "HS256"
  TOKEN_PREFIX_LENGTH = 8

  has_paper_trail skip: [:token_digest]

  enum :token_type, %i[access refresh pat]

  include Catalyst::Admin::ApiToken

  belongs_to :user, class_name: Catalyst.config.user_class.to_s

  attr_readonly :user_id, :token_type, :token_digest, :token_prefix

  # The full token, available only on the instance that created it. The database keeps its digest.
  attr_reader :token

  scope :user_only, -> { where(user_id: Current.user&.id) }
  scope :live, -> { where(expires_at: [nil, Time.current..]) }
  scope :expired, -> { where(expires_at: ...Time.current) }

  validates :token_digest, presence: true, on: :create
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

  def self.digest(token)
    Catalyst::Mcp::Oauth.digest(token)
  end

  def self.find_live_pat(token)
    live.pat.find_by(token_digest: digest(token)) if token.present?
  end

  def self.verify!(token, token_type: "access")
    data = JWT.decode(token, jwt_secret(token_type), true, algorithm: JWT_ALGORITHM).first.with_indifferent_access
    raise StandardError, "Invalid token" unless data.key?(:user_id)

    token_record = live.find_by(token_digest: digest(token), user_id: data[:user_id], token_type:)
    raise StandardError, "Token not found" unless token_record

    token_record
  end

  def self.jwt_secret(token_type)
    Rails.application.credentials.dig(:auth, :"#{token_type}_token_secret").presence ||
      raise(StandardError, "Missing auth.#{token_type}_token_secret in credentials")
  end
  private_class_method :jwt_secret

  private

  def generate_token
    @token ||= %w[access refresh].include?(token_type) ? generate_jwt_token : SecureRandom.hex(32)
    self.token_digest = self.class.digest(@token)
    self.token_prefix = @token.first(TOKEN_PREFIX_LENGTH)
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

    JWT.encode(payload, self.class.send(:jwt_secret, token_type), JWT_ALGORITHM)
  end

  def set_expires_at
    self.expires_at ||= (token_type == "refresh") ? 6.months.from_now : 2.hours.from_now
  end
end
