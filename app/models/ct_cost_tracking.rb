class CtCostTracking < ApplicationRecord
  include CmAdmin::CtCostTracking

  has_paper_trail

  has_one_attached :request_payload

  belongs_to :trackable, polymorphic: true

  scope :only_current_user, lambda {
    where(trackable_type: "CtBotMessage", trackable_id: CtBotMessage.only_current_user.select(:id))
      .or(where(trackable_type: "CtBotTranscription", trackable_id: CtBotTranscription.only_current_user.select(:id)))
      .distinct
  }

  monetize :total_cost_cents, allow_nil: true

  after_commit :refresh_trackable_total_cost, on: %i[create destroy], if: -> { total_cost_cents.present? }

  def request_payload_json
    return unless request_payload.attached?

    @request_payload_json ||= JSON.parse(request_payload.download).with_indifferent_access
  end

  private

  def refresh_trackable_total_cost
    trackable.refresh_total_cost! if trackable&.persisted? && trackable.respond_to?(:refresh_total_cost!)
  end
end
