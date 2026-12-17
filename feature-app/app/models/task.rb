class Task < ApplicationRecord
  include Trackable

  enum :status, {backlog: 0, in_progress: 1, blocked: 2, done: 3}
  store_accessor :status_change_log, *statuses.keys.flat_map { |status| ["#{status}_at", "#{status}_by"] }

  belongs_to :project, inverse_of: :tasks
  has_many :task_assignments, dependent: :destroy, inverse_of: :task
  has_many :users, through: :task_assignments
  has_one_attached :specification
  has_many_attached :evidence_files
  has_rich_text :acceptance_criteria

  normalizes :notification_email, with: ->(email) { email&.downcase }
  normalizes :deliverable_formats, :required_checks, with: ->(values) { Array(values).compact_blank.uniq }

  validates :title, presence: true, uniqueness: {scope: :project_id, case_sensitive: false}
  validates :notification_email, email: true, uniqueness: true, allow_blank: true
  validates :estimated_hours, numericality: {greater_than_or_equal_to: 0}, allow_nil: true
  validates :effort_points, numericality: {only_integer: true, greater_than_or_equal_to: 0}, allow_nil: true
  validates :position, numericality: {only_integer: true, greater_than: 0}
  validate :chronological_dates

  after_create :set_formatted_id
  after_commit :update_status_change_log, if: :saved_change_to_status?

  def ct_display_name = title
  def assigned_user_names = users.map(&:full_name).join(", ")

  include Catalyst::Admin::Task

  private

  def chronological_dates
    errors.add(:due_on, "must be on or after the start date") if starts_on && due_on && starts_on > due_on
  end

  def set_formatted_id
    update_column(:formatted_id, "TASK - #{id}")
  end

  def update_status_change_log
    update!("#{status}_at" => Time.current, "#{status}_by" => Current.user&.id)
  end
end
