class ExpenseClaim < ApplicationRecord
  has_paper_trail

  include Catalyst::Admin::ExpenseClaim
  include Trackable

  enum :payment_state, {unpaid: 0, scheduled: 1, paid: 2}

  belongs_to :user, optional: true

  validates :title, :amount, presence: true
  validates :amount, numericality: {greater_than: 0}, allow_nil: true
  validates :rejection_comment, presence: true, if: :rejected?
  validates :revision_comment, presence: true, if: -> { draft? && submitted_at.present? }
  validate :payment_scheduled_only_when_approved

  def submit
    transition_to!(:submitted, on: :status)
  end

  def reject(rejection_comment)
    transition_to!(:rejected, on: :status, rejection_comment:)
  end

  def request_changes(revision_comment:)
    transition_to!(:draft, on: :status, revision_comment:)
  end

  private

  def payment_scheduled_only_when_approved
    return unless will_save_change_to_payment_state? && scheduled? && !approved?

    errors.add(:payment_state, "can be scheduled only for approved claims")
  end
end
