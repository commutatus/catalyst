class CmWebhook < ApplicationRecord
  belongs_to :webhookable, polymorphic: true

  validates :url, presence: true, format: { with: URI::regexp(%w[http https]), message: "must be a valid URL" }
  validates :status, inclusion: { in: %w[active inactive], message: "must be active or inactive" }
  
  enum :status, %i[active inactive]

  scope :active, -> { where(status: :active) }
  scope :inactive, -> { where(status: :inactive) }

  before_validation :normalize_url

  private

  def normalize_url
    return unless url.present?
    self.url = url.strip
    self.url = "https://#{url}" unless url.match?(/\Ahttps?:\/\//)
  end
end
