class CtCostTracking < ApplicationRecord
  include CmAdmin::CtCostTracking

  has_paper_trail

  has_one_attached :request_payload

  belongs_to :trackable, polymorphic: true

  monetize :total_cost_cents, allow_nil: true

  def request_payload_json
    return unless request_payload.attached?

    @request_payload_json ||= JSON.parse(request_payload.download).with_indifferent_access
  end
end
