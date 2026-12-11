class Catalyst::OnboardingProgress < ApplicationRecord
  self.table_name = "ct_onboarding_progresses"

  include Trackable

  belongs_to :owner, polymorphic: true

  def mark_announced! = stamp!(:announced_at)

  def mark_dismissed! = stamp!(:announced_at, :dismissed_at)

  def mark_completed! = stamp!(:announced_at, :completed_at)

  private

  # Keeps the first time of each event, so a replayed tour doesn't move the dates.
  def stamp!(*columns)
    update!(columns.to_h { |column| [column, self[column] || Time.current] })
  end
end
