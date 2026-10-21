class ApiToken < ApplicationRecord
  include CmAdmin::ApiToken

  belongs_to :user

  enum :status, %i[live expired]
  enum :token_type, %i[access refresh pat]

  validates :token, presence: true
  validates :token_type, presence: true
  validates :name, presence: true, if: :pat?
  validates :name, length: { maximum: 100 }

  before_validation :generate_token, on: :create

  delegate :full_name, to: :user, prefix: true

  private

  def generate_token
    self.token ||= SecureRandom.hex(32)
  end
end
