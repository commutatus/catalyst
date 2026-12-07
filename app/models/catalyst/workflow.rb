# A scheduled report or automation stored as data, usually created by Catalyst AI. Each edit to its definition is kept as
# a Catalyst::WorkflowVersion, runs are recorded as Catalyst::WorkflowRun, and every run executes as the owner, so a
# workflow can never read more than its owner can see when it runs.
class Catalyst::Workflow < ApplicationRecord
  self.table_name = "ct_workflows"

  has_paper_trail

  STATUS_BADGE_CLASS = {active: "ct-badge-green", paused: "ct-badge-gray", auto_paused: "ct-badge-red"}.freeze
  CONTENT_ATTRIBUTES = %w[cron_string time_zone].freeze

  include Catalyst::Admin::Workflow

  enum :status, {active: 0, paused: 1, auto_paused: 2}, validate: true
  enum :created_via, {admin: "admin", mcp: "mcp"}, prefix: true, validate: true

  belongs_to :owner, class_name: Catalyst.config.user_class.to_s
  belongs_to :current_version, class_name: "Catalyst::WorkflowVersion", optional: true
  # Runs go first: they reference versions, which refuse to be deleted while a run points at them.
  has_many :runs, -> { order(scheduled_for: :desc) }, class_name: "Catalyst::WorkflowRun", foreign_key: :workflow_id,
    inverse_of: :workflow, dependent: :destroy
  has_many :versions, -> { order(number: :desc) }, class_name: "Catalyst::WorkflowVersion", foreign_key: :workflow_id,
    inverse_of: :workflow, dependent: :destroy
  has_one :last_run, -> { order(scheduled_for: :desc) }, class_name: "Catalyst::WorkflowRun", foreign_key: :workflow_id

  validates :name, presence: true, length: {maximum: 100}
  validates :description, length: {maximum: 1000}
  validates :cron_string, :time_zone, presence: true
  validate :schedule_is_valid
  validate :definition_is_valid
  validate :only_owner_changes_content, on: :update

  before_validation :assign_owner_and_source, on: :create
  before_save :schedule_next_run, if: :reschedule_needed?
  after_save :record_pending_version

  scope :only_owned, -> { where(owner: ::Current.user) }
  scope :due, ->(now = Time.current) { active.where(next_run_at: ..now) }

  def schedule = Catalyst::Workflows::Schedule.new(cron_string, time_zone)

  def definition = @pending_definition || current_version&.definition || {}

  def definition_json = definition.present? ? JSON.pretty_generate(definition) : ""

  # Forms and the MCP create/update tools send the definition as JSON text; only a real change makes a new version.
  def definition_json=(value)
    @definition_parse_error = nil
    parsed = value.is_a?(String) ? JSON.parse(value.presence || "{}") : value.to_h
    if parsed.is_a?(Hash)
      parsed = parsed.deep_stringify_keys
      @pending_definition = parsed unless parsed == current_version&.definition
    else
      @definition_parse_error = "must be a JSON object"
    end
  rescue JSON::ParserError => e
    @definition_parse_error = "is not valid JSON (#{e.message.truncate(80)})"
  end

  def schedule_description
    upcoming = schedule.upcoming(1).first
    upcoming ? "#{cron_string} (#{time_zone}), next #{upcoming.strftime("%a %d %b %Y %H:%M %Z")}" : cron_string
  end

  def last_run_state = last_run&.state || "never_run"

  def owner_name = owner.try(:full_name) || owner.try(:email)

  def run_now!(triggered_by: ::Current.user)
    raise Catalyst::Workflows::Error, "#{name} has no definition yet" if current_version.nil?

    run = runs.create!(workflow_version: current_version, scheduled_for: Time.current, trigger: :manual,
      triggered_by_id: triggered_by&.id)
    run.enqueue_after_commit
    run
  end

  def pause! = update!(status: :paused)

  def resume! = update!(status: :active, failure_streak: 0)

  def record_success!
    update_columns(failure_streak: 0, last_run_at: Time.current, updated_at: Time.current)
  end

  # Returns true when this failure paused the workflow.
  def record_failure!
    streak = failure_streak + 1
    pause = streak >= Catalyst::Workflows::AUTO_PAUSE_AFTER && active?
    attributes = {failure_streak: streak, last_run_at: Time.current, updated_at: Time.current}
    attributes[:status] = self.class.statuses[:auto_paused] if pause
    update_columns(attributes)
    pause
  end

  private

  def assign_owner_and_source
    self.owner ||= ::Current.user
    mcp_marker = defined?(Catalyst::Mcp::AUDIT_MARKER) && Catalyst::Current.action_type.to_s.end_with?(Catalyst::Mcp::AUDIT_MARKER)
    self.created_via = "mcp" if mcp_marker
  end

  def schedule_is_valid
    return if cron_string.blank? || time_zone.blank?

    schedule.errors.each { |message| errors.add(:cron_string, message) }
  end

  def definition_is_valid
    return errors.add(:definition_json, @definition_parse_error) if @definition_parse_error
    return errors.add(:definition_json, "can't be blank") if new_record? && @pending_definition.blank?
    return if @pending_definition.nil?

    Catalyst::Workflows::Definition.new(@pending_definition).errors.each { |message| errors.add(:definition_json, message) }
  end

  # The workflow runs with the owner's access, so letting someone else rewrite it would let them read through the
  # owner's permissions. Others may still pause, resume or run it.
  def only_owner_changes_content
    return if ::Current.user.nil? || ::Current.user.id == owner_id
    return unless @pending_definition || (changed & CONTENT_ATTRIBUTES).any?

    errors.add(:base, "Only the owner can change this workflow's schedule or steps; pause it or ask the owner instead")
  end

  def reschedule_needed?
    new_record? || (changed & CONTENT_ATTRIBUTES).any? || status_changed?
  end

  # Missed runs are skipped: the next run is always counted from now, so an outage never sends a backlog of reports.
  def schedule_next_run
    self.next_run_at = active? ? schedule.next_time : nil
  end

  def record_pending_version
    return if @pending_definition.nil?

    definition = @pending_definition
    @pending_definition = nil
    version = versions.create!(number: (versions.maximum(:number) || 0) + 1, definition:, created_by_id: ::Current.user&.id)
    update_column(:current_version_id, version.id)
    self.current_version = version
  end
end
