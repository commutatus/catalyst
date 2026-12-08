require "useragent"

class Catalyst::SupportTicket < ApplicationRecord
  self.table_name = "ct_support_tickets"

  enum :platform_status, {submitted: 0, in_progress: 1, waiting_for_your_response: 2, resolved: 3, closed: 4}
  enum :bridge_status, {new_ticket: 0, investigating: 1, waiting_for_info: 2, resolved_ticket: 3, done: 4}
  enum :priority, {low: 0, medium: 1, high: 2, critical: 3}

  include Catalyst::Admin::SupportTicket
  include BridgeSync

  has_paper_trail

  after_commit :send_status_update_email
  after_commit :set_assignees, on: :create

  # Created by is from Application
  belongs_to :created_by, class_name: Catalyst.config.user_class.to_s, foreign_key: "created_by_id",
    optional: true
  # Updated by is from Bridge
  belongs_to :updated_by, class_name: Catalyst.config.user_class.to_s, foreign_key: "updated_by_id",
    optional: true

  delegate :installation_name, to: :catalyst_installation, prefix: true, allow_nil: true

  has_rich_text :description

  has_many_attached :attachments
  has_many :comments, as: :commentable, dependent: :destroy, class_name: "Catalyst::Comment"
  has_many :ct_support_ticket_employees, dependent: :destroy, class_name: "Catalyst::SupportTicketEmployee",
    foreign_key: :ct_support_ticket_id
  has_many :assignees, through: :ct_support_ticket_employees, source: :employee
  has_many :tasks, dependent: :destroy, foreign_key: :ct_support_ticket_id

  validates :name, presence: true
  validates :description, presence: true
  validate :bridge_project_key, unless: -> { Catalyst.bridge_platform? }
  validates :platform_ticket_id, presence: true, uniqueness: {scope: :catalyst_installation_id},
    if: -> { Catalyst.bridge_platform? }

  before_validation :set_defaults

  scope :by_current_user, -> { where(created_by_id: Current.user&.id) }
  scope :assigned_to_employee, lambda {
    joins(:ct_support_ticket_employees).where(ct_support_ticket_employees: {employee_id: Current.user&.employee_id})
  }
  scope :assignee_filter, lambda { |assignee_ids, _condition = nil|
    return all if assignee_ids.blank?

    joins(:ct_support_ticket_employees).where(ct_support_ticket_employees: {employee_id: assignee_ids})
  }

  scope :search_query, lambda { |query|
    return all if query.blank?

    user_class = Catalyst.config.user_class
    user_columns = user_class.column_names.select { |name| %w[email first_name last_name name].include?(name.to_s) }
    search_pattern = "%#{query}%"
    user_arel_table = user_class.arel_table
    conditions = [
      arel_table[:name].matches(search_pattern),
      arel_table[:description].matches(search_pattern),
      *user_columns.map { |column| user_arel_table[column].matches(search_pattern) }
    ]

    joins(:created_by).where(conditions.reduce(&:or))
  }

  def catalyst_installation
    return nil unless Catalyst.bridge_platform?

    CatalystInstallation.find_by(id: catalyst_installation_id)
  end

  def assignee_names
    assignees.map(&:full_name).join(", ")
  end

  def ct_link
    "#{Rails.application.credentials[:be_url]}#{Catalyst::Engine.mount_path}/ct_support_tickets/#{id}"
  end

  def move_to_investigating
    update(
      bridge_status: :investigating,
      platform_status: :in_progress,
      updated_by_id: Current.user&.id,
      updated_by_name: Current.user&.ct_display_name
    )
  end

  def move_to_waiting_for_info
    update(
      bridge_status: :waiting_for_info,
      platform_status: :waiting_for_your_response,
      updated_by_id: Current.user&.id,
      updated_by_name: Current.user&.ct_display_name
    )
  end

  def move_to_resolved
    update(
      bridge_status: :resolved_ticket,
      platform_status: :resolved,
      updated_by_id: Current.user&.id,
      updated_by_name: Current.user&.ct_display_name
    )
  end

  def move_to_done
    update(
      bridge_status: :done,
      platform_status: :closed,
      updated_by_id: Current.user&.id,
      updated_by_name: Current.user&.ct_display_name
    )
  end

  private

  # For project other than bridge platform, Ensure project key is valid
  def bridge_project_key
    key = Catalyst.bridge_project_key
    errors.add(:base, "Project key is missing from credentials") if key.blank?

    return if key.blank?

    validate_project_key
  end

  def validate_project_key
    response_json = Catalyst::SupportTicket.make_request(
      "#{BRIDGE_APP_URL}/catalyst_installations/validate_project_key", "GET",
      {project_key: Catalyst.bridge_project_key}
    )
    return unless response_json.blank? || response_json["valid"] != true

    errors.add(:base,
      "Invalid project key identified. Please reach out to your system administrator to verify the correct project key.")
  end

  def set_defaults
    return if Catalyst.bridge_platform?

    parsed_ua = ::UserAgent.parse(Catalyst::Current.user_agent)
    self.browser_name ||= parsed_ua.browser
    self.browser_version ||= parsed_ua.version.to_s
    self.created_by_id ||= Current.user&.id
    self.created_by_name ||= Current.user&.ct_display_name || Current.user&.name
    self.created_by_email ||= Current.user&.email
  end

  def set_assignees
    return unless catalyst_installation.present?

    project = catalyst_installation.project
    return unless project

    self.assignee_ids = project.designated_assignee_ids
    save!
  end

  def send_status_update_email
    return unless saved_change_to_platform_status?

    subject = "🔄 Ticket Status Updated: [##{id}] → [#{platform_status.titleize}]"

    Catalyst.send_email(
      to: created_by_email,
      subject: subject,
      partial_file_path: "catalyst/mailers/ct_support_ticket/status_update",
      partial_locals: {ticket: self},
      button_text: "View Ticket",
      button_link: ct_link
    )
  end
end
