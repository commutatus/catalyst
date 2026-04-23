class CmWebhook < ApplicationRecord
  belongs_to :webhookable, polymorphic: true

  validates :url, presence: true, format: { with: URI::DEFAULT_PARSER.make_regexp(%w[http https]), message: "must be a valid URL" }

  before_validation :normalize_url

  private

  def normalize_url
    return unless url.present?

    self.url = url.strip
    self.url = "https://#{url}" unless url.match?(%r{\Ahttps?://})
  end
end
