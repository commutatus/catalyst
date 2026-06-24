require 'useragent'

class CmSupportTicket < ApplicationRecord
  enum :platform_status, { submitted: 0, in_progress: 1, waiting_for_your_response: 2, resolved: 3, closed: 4 }
  enum :bridge_status, { new_ticket: 0, investigating: 1, waiting_for_info: 2, resolved_ticket: 3, done: 4 }
  enum :priority, { low: 0, medium: 1, high: 2, critical: 3 }

  include CmAdmin::CmSupportTicket
  include BridgeSync

  has_paper_trail

  after_commit :send_status_update_email
  after_commit :set_assignees, on: :create

  # Created by is from Application
  belongs_to :created_by, class_name: 'User', foreign_key: 'created_by_id', optional: true
  # Updated by is from Bridge
  belongs_to :updated_by, class_name: 'User', foreign_key: 'updated_by_id', optional: true

  delegate :installation_name, to: :cm_admin_installation, prefix: true, allow_nil: true

  has_rich_text :description

  has_many_attached :attachments
  has_many :comments, as: :commentable, dependent: :destroy, class_name: 'CmComment'
  has_many :cm_support_ticket_employees, dependent: :destroy
  has_many :assignees, through: :cm_support_ticket_employees, source: :employee
  has_many :tasks, dependent: :destroy

  validates :name, presence: true
  validates :description, presence: true
  validate :bridge_project_key, unless: -> { CmAdmin.bridge_platform? }
  validates :platform_ticket_id, presence: true, uniqueness: true, if: -> { CmAdmin.bridge_platform? }

  before_validation :set_defaults

  scope :by_current_user, -> { where(created_by_id: Current.user&.id) }
  scope :assigned_to_employee, lambda {
    joins(:cm_support_ticket_employees).where(cm_support_ticket_employees: { employee_id: Current.user&.employee_id })
  }
  scope :assignee_filter, lambda { |assignee_ids|
    return all if assignee_ids.blank?

    joins(:cm_support_ticket_employees).where(cm_support_ticket_employees: { employee_id: assignee_ids })
  }

  scope :installation_filter, lambda { |installation_ids|
    return all if installation_ids.blank?

    where(cm_admin_installation_id: installation_ids)
  }

  scope :search_query, lambda { |query|
    return all if query.blank?

    user_columns = User.column_names.select { |name| %w[email first_name last_name name].include?(name.to_s) }
    user_conditions = user_columns.map { |col| "users.#{col} ILIKE :q" }.join(' OR ')
    user_join = "LEFT OUTER JOIN users ON users.id = cm_support_tickets.created_by_id"
    description_join = "LEFT OUTER JOIN action_text_rich_texts ON action_text_rich_texts.record_type = 'CmSupportTicket' " \
                       "AND action_text_rich_texts.record_id = cm_support_tickets.id " \
                       "AND action_text_rich_texts.name = 'description'"

    description_search = "regexp_replace(action_text_rich_texts.body, '<[^>]+>', '', 'g') ILIKE :q"
    where_clause = "cm_support_tickets.id::text ILIKE :q OR cm_support_tickets.name ILIKE :q OR #{description_search}"
    where_clause += " OR #{user_conditions}" if user_conditions.present?

    joins(user_join).joins(description_join).where(where_clause, q: "%#{query}%").distinct
  }

  def cm_admin_installation
    return nil unless CmAdmin.bridge_platform?

    CmAdminInstallation.find_by(id: cm_admin_installation_id)
  end

  def assignee_names
    assignees.map(&:full_name).join(", ")
  end

  def cm_link
    "#{Rails.application.credentials[:be_url]}/cm_admin/cm_support_tickets/#{id}"
  end

  def move_to_investigating
    update(
      bridge_status: :investigating,
      platform_status: :in_progress,
      updated_by_id: Current.user&.id,
      updated_by_name: Current.user&.cm_display_name
    )
  end

  def move_to_waiting_for_info
    update(
      bridge_status: :waiting_for_info,
      platform_status: :waiting_for_your_response,
      updated_by_id: Current.user&.id,
      updated_by_name: Current.user&.cm_display_name
    )
  end

  def move_to_resolved
    update(
      bridge_status: :resolved_ticket,
      platform_status: :resolved,
      updated_by_id: Current.user&.id,
      updated_by_name: Current.user&.cm_display_name
    )
  end

  def move_to_done
    update(
      bridge_status: :done,
      platform_status: :closed,
      updated_by_id: Current.user&.id,
      updated_by_name: Current.user&.cm_display_name
    )
  end

  private

  # For project other than bridge platform, Ensure project key is valid
  def bridge_project_key
    key = CmAdmin.bridge_project_key
    errors.add(:base, 'Project key is missing from credentials') if key.blank?

    return if key.blank?

    validate_project_key
  end

  def validate_project_key
    response_json = CmSupportTicket.make_request(
      "#{BRIDGE_APP_URL}/cm_admin_installations/validate_project_key", 'GET',
      { project_key: CmAdmin.bridge_project_key }
    )
    return unless response_json.blank? || response_json['valid'] != true

      errors.add(:base,
                 'Invalid project key identified. Please reach out to your system administrator to verify the correct project key.')
  end

  def set_defaults
    return if CmAdmin.bridge_platform?

    parsed_ua = ::UserAgent.parse(CmCurrent.user_agent)
    self.browser_name ||= parsed_ua.browser
    self.browser_version ||= parsed_ua.version.to_s
    self.created_by_id ||= Current.user&.id
    self.created_by_name ||= Current.user&.cm_display_name || Current.user&.name
    self.created_by_email ||= Current.user&.email
  end

  def set_assignees
    return unless cm_admin_installation.present?

    project = cm_admin_installation.project
    return unless project

    self.assignee_ids = project.designated_assignee_ids
    save!
  end

  def send_status_update_email
    return unless saved_change_to_platform_status?

    subject = "🔄 Ticket Status Updated: [##{id}] → [#{platform_status.titleize}]"

    CmAdmin.send_email(
      to: created_by_email,
      subject: subject,
      partial_file_path: 'cm_admin/mailers/cm_support_ticket/status_update',
      partial_locals: { ticket: self },
      button_text: 'View Ticket',
      button_link: cm_link
    )
  end
end
