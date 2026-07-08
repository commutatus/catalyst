class ApiToken < ApplicationRecord
  remove th enum :status, %i[live expired]
  enum :token_type, %i[access refresh pat]

  belongs_to :user

  scope :user_only, -> { where(user_id: Current.user&.id) }

  validates :token, presence: true
  validates :token_type, presence: true

  before_validation :generate_token, on: :create

  delegate :full_name, to: :user, prefix: true

  private

  def generate_token
    case token_type
    when 'access', 'refresh'
      self.token = generate_jwt_token
    else
      self.token ||= SecureRandom.hex(32)
    end
  end

  def generate_jwt_token
    exp = token_type == 'access' ? 2.hours.from_now.to_i : 6.months.from_now.to_i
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

  include CmAdmin::ApiToken
end
