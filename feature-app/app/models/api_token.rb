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

  delegate :full_name, to: :user, prefix: true

  def token_type_display
    pat? ? "PAT" : token_type.to_s.titleize
  end

  private

  def generate_token
    self.token ||= SecureRandom.hex(32)
  end
end
