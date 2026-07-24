class CmWebhookLog < ApplicationRecord
  enum :status, %i[received processed failed]

  include CmAdmin::CmWebhookLog

  belongs_to :record, polymorphic: true, optional: true

  validates :source, presence: true
  validate :payload_must_not_be_nil

  def display_name
    "#{source} ##{id}"
  end

  scope :search_across, lambda { |query|
    where(
      'id::text ILIKE :q OR source ILIKE :q OR event_type ILIKE :q OR external_id ILIKE :q OR error_message ILIKE :q',
      q: "%#{query}%"
    )
  }

  private

  def payload_must_not_be_nil
    errors.add(:payload, "can't be nil") if payload.nil?
  end
end
