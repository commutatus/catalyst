require "securerandom"

class Catalyst::WorkflowEvent < ApplicationRecord
  self.table_name = "ct_workflow_events"

  EVENT_TYPES = %w[record.created record.updated record.destroyed].freeze

  include Trackable

  enum :status, {pending: 0, processing: 1, processed: 2, failed: 3}

  before_validation :assign_uuid, on: :create

  validates :uuid, :event_type, :record_type, :record_id, presence: true
  validates :event_type, inclusion: {in: EVENT_TYPES}

  private

  def assign_uuid
    self.uuid ||= SecureRandom.uuid
  end
end
