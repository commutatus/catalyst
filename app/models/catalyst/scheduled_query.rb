# frozen_string_literal: true

class Catalyst::ScheduledQuery < ApplicationRecord
  self.table_name = "ct_scheduled_queries"

  has_paper_trail
  include Trackable
  include Catalyst::Admin::ScheduledQuery

  PREDEFINED_CRON_STRING = {
    "@hourly" => "0 * * * *",
    "@daily" => "0 0 * * *",
    "@weekly" => "0 0 * * 0",
    "@monthly" => "0 0 1 * *",
    "@yearly" => "0 0 1 1 *"
  }.freeze
  READ_ONLY_TOOL_SUFFIXES = %w[_list _get _aggregate].freeze
  # The only write tools a step may run, because both just email the creator.
  EXPORT_TOOL = "file_export_create"
  EMAIL_TOOL = "send_email"
  MAX_STEPS = 5
  FREQUENCY_LABELS = {31_536_000 => "Yearly", 2_592_000 => "Monthly", 604_800 => "Weekly", 86_400 => "Daily", 3_600 => "Hourly"}.freeze

  enum :status, %i[disabled active]

  has_many :scheduled_query_logs, class_name: "Catalyst::ScheduledQueryLog", foreign_key: :scheduled_query_id, dependent: :destroy
  has_one :last_run_log, -> { order(completed_at: :desc) }, class_name: "Catalyst::ScheduledQueryLog", foreign_key: :scheduled_query_id

  validates :name, :cron_string, presence: true
  validates :name, uniqueness: true
  validate :steps_must_be_runnable

  # Runs touch last_run_at, so only re-register the cron job when the schedule itself changed.
  after_save_commit :schedule_job, if: -> { previously_new_record? || saved_change_to_name? || saved_change_to_cron_string? || saved_change_to_status? }
  after_destroy :remove_job

  scope :filter_last_run_status, lambda { |status, _condition = nil|
    logs = (status == "scheduled") ? {id: nil} : {status:}
    left_joins(:scheduled_query_logs).where(ct_scheduled_query_logs: logs).distinct
  }

  def steps=(value)
    super(value.is_a?(String) ? parse_json(value) : value)
  end

  def steps_json
    JSON.pretty_generate(steps.presence || [])
  end

  def steps_json=(value)
    self.steps = value
  end

  def tool_names
    Array(steps).map { |step| step["tool"] }.join(" → ")
  end

  def formatted_cron_string
    PREDEFINED_CRON_STRING[cron_string].presence || cron_string
  end

  def schedule_job
    Sidekiq::Cron::Job.find(name_before_last_save)&.destroy if saved_change_to_name?
    remove_job
    Sidekiq::Cron::Job.create(name:, cron: formatted_cron_string, class: "ScheduledQueryRunJob", args: [id],
      queue: "ct_cron", namespace: "ct_cron")
    Sidekiq::Cron::Job.find(name)&.disable! if disabled?
  end

  def execute_job
    Sidekiq::Cron::Job.find(name)&.enqueue! if active?
  end

  def last_run_status
    last_run_log&.status || "scheduled"
  end

  def last_run_output
    last_run_log&.execution_log&.truncate(1000)
  end

  def next_run_at
    return if disabled? || cron_fugit.nil?

    cron_fugit.next_time&.to_t&.in_time_zone(Time.zone)
  end

  def cron_description
    cron = cron_fugit
    return unless cron

    days = cron.weekdays&.flatten&.compact
    if cron.hours.blank?
      frequency_description(cron)
    elsif cron.hours.size > 1 && cron.weekdays.blank? && cron.monthdays.blank? && cron.months.blank?
      (cron.minutes == [0]) ? "Every hour" : "Every hour at minute #{cron.minutes.join(", ")}"
    elsif days.present?
      "Every #{days.sort.map { |day| Date::DAYNAMES[day] }.join(", ")} at #{cron_time(cron)}"
    elsif cron.monthdays.present? && cron.months.blank?
      "Every month on the #{cron.monthdays.sort.map(&:ordinalize).join(", ")} at #{cron_time(cron)}"
    elsif cron.monthdays.blank? && cron.months.blank?
      "Every day at #{cron_time(cron)}"
    else
      frequency_description(cron) || formatted_cron_string
    end
  end

  def workflow_flowchart
    WorkflowDiagram.new(self).to_component_args
  end

  private

  def remove_job
    Sidekiq::Cron::Job.find(name)&.destroy
  end

  def cron_fugit
    @cron_fugit ||= Fugit.parse_cron(formatted_cron_string)
  end

  def cron_time(cron)
    format("%02d:%02d %s", cron.hours.first, cron.minutes.first || 0, Time.zone.now.strftime("%Z"))
  end

  def frequency_description(cron)
    if cron.hours.blank? && cron.monthdays.blank? && cron.months.blank? && cron.weekdays.blank?
      minutes = cron.minutes
      return "Every hour" if minutes == [0]

      steps = minutes.each_cons(2).map { |a, b| b - a }.uniq
      return "Every #{steps.first} minutes" if minutes.size > 1 && steps.size == 1
    end

    FREQUENCY_LABELS[cron.rough_frequency]
  end

  def parse_json(value)
    JSON.parse(value)
  rescue JSON::ParserError
    @steps_parse_failed = true
    []
  end

  def steps_must_be_runnable
    return errors.add(:steps, "must be valid JSON") if @steps_parse_failed
    return errors.add(:steps, "must be a list of 1 to #{MAX_STEPS} steps") unless steps.is_a?(Array) && steps.size.between?(1, MAX_STEPS)

    steps.each.with_index(1) do |step, number|
      error = step_error(step)
      errors.add(:base, "Step #{number} #{error}") if error
    end
  end

  def step_error(step)
    return "must be an object with a tool" unless step.is_a?(Hash) && step["tool"].is_a?(String) && step["tool"].present?
    return "arguments must be an object" unless step.fetch("arguments", {}).is_a?(Hash)

    tool = step["tool"]
    return if [EXPORT_TOOL, EMAIL_TOOL].include?(tool) || READ_ONLY_TOOL_SUFFIXES.any? { |suffix| tool.end_with?(suffix) }

    "must be a read-only tool (list, get or aggregate), #{EXPORT_TOOL} or #{EMAIL_TOOL}"
  end
end
