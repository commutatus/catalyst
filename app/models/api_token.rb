class ApiToken < ApplicationRecord
  include CmAdmin::ApiToken

  belongs_to :user

  scope :user_only, -> { where(user_id: Current.user&.id) }

  enum :status, %i[live expired]
  enum :token_type, %i[access refresh pat]

  validates :token, presence: true
  validates :token_type, presence: true

  before_validation :generate_token, on: :create

  delegate :full_name, to: :user, prefix: true

  private

  def generate_token
    self.token ||= SecureRandom.hex(32)
  end
end
