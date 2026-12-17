class Project < ApplicationRecord
  include Trackable

  enum :status, {planned: 0, active: 1, completed: 2, archived: 3}
  store_accessor :status_change_log, *statuses.keys.flat_map { |status| ["#{status}_at", "#{status}_by"] }

  has_many :tasks, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :project
  accepts_nested_attributes_for :tasks, allow_destroy: true, reject_if: :all_blank
  has_one_attached :brief
  has_many_attached :resources
  has_rich_text :objectives

  normalizes :contact_email, with: ->(email) { email&.downcase }
  normalizes :focus_areas, :compliance_checks, :related_project_ids, with: ->(values) { Array(values).compact_blank.uniq }

  validates :name, presence: true, uniqueness: {case_sensitive: false}
  validates :contact_email, email: true, uniqueness: true, allow_blank: true
  validates :budget_amount, numericality: {greater_than_or_equal_to: 0}, allow_nil: true
  validates :team_capacity, numericality: {only_integer: true, greater_than_or_equal_to: 0}, allow_nil: true
  validate :chronological_dates

  after_create :set_formatted_id
  after_commit :update_status_change_log, if: :saved_change_to_status?

  scope :planning_options, ->(search:, **) { where("name ILIKE ?", "%#{sanitize_sql_like(search.to_s)}%").order(:name) }

  def ct_display_name = name

  include Catalyst::Admin::Project

  private

  def chronological_dates
    errors.add(:ends_on, "must be on or after the start date") if starts_on && ends_on && starts_on > ends_on
  end

  def set_formatted_id
    update_column(:formatted_id, "PROJ - #{id}")
  end

  def update_status_change_log
    update!("#{status}_at" => Time.current, "#{status}_by" => Current.user&.id)
  end
end
