class Catalyst::ApiToken < ApplicationRecord
  self.table_name = "api_tokens"

  has_paper_trail

  include Catalyst::Admin::ApiToken

  belongs_to :user, class_name: Catalyst.config.user_class.to_s

  enum :token_type, %i[access refresh pat]

  validates :token, presence: true
  validates :token_type, presence: true
  validates :name, presence: true
  validates :name, length: {maximum: 100}

  before_validation :generate_token, on: :create

  delegate :full_name, to: :user, prefix: true

  scope :user_only, -> { where(user_id: Current.user&.id) }
  scope :live, -> { where(expires_at: [nil, Time.current..]) }
  scope :expired, -> { where(expires_at: ...Time.current) }

  def token_type_display
    pat? ? "PAT" : token_type.to_s.titleize
  end

  def ct_display_name
    "[#{id}] #{name}"
  end

  def self.find_live_pat(token)
    where(token_type: :pat)
      .where("expires_at IS NULL OR expires_at > ?", Time.current)
      .find_by(token:)
  end

  # Expiry is derived solely from expires_at; there is no stored status column.
  def live?
    expires_at.nil? || expires_at.future?
  end

  def expired?
    !live?
  end

  def status
    live? ? "live" : "expired"
  end

  private

  def generate_token
    self.token ||= SecureRandom.hex(32)
  end
end
