class CmComment < ApplicationRecord
  include BridgeSync
  has_paper_trail

  has_rich_text :content

  include CmAdmin::CmComment

  belongs_to :commenter, polymorphic: true, optional: true
  belongs_to :commentable, polymorphic: true

  has_many :user_mentions, as: :mentionable, dependent: :destroy, class_name: 'CmUserMention'

  validates :content, presence: true

  after_commit :create_user_mentions, on: :create
  after_commit :send_comment_created_notification, on: :create

  before_validation :set_defaults

  scope :by_current_user, ->(user = Current.user) { where(commenter: user) }

  def mentioned_records
    html_doc = Nokogiri::HTML.fragment(content.to_s)
    html_doc.css('action-text-attachment[content-type="application/vnd.actiontext.mention"]').map do |node|
      ActionText::Attachable.from_attachable_sgid(node['sgid'])
    end
  end

  def cm_link
    commentable_type = commentable.class.name.underscore.pluralize
    "#{Rails.application.credentials[:be_url]}/#{CmAdmin::Engine.mount_path}/#{commentable_type}/#{commentable_id}/comments#comment-#{id}"
  end

  private

  def create_user_mentions
    return if commentable.instance_of?(CmSupportTicket)
    return if mentioned_records.blank?

    mentioned_records.each do |record|
      ::CmUserMention.find_or_create_by!(mentioned: record, mentionable: self)
    end
  end

  def set_defaults
    self.created_by_name ||= Current.user&.cm_display_name || Current.user&.name
    self.created_by_email ||= Current.user&.email
  end

  def send_comment_created_notification
    return unless commentable.instance_of?(CmSupportTicket)
    return unless CmAdmin.bridge_platform?

    subject        = "💬 New Comment on Support Ticket [##{commentable.platform_ticket_id}]"
    bridge_app_url = Rails.application.routes.default_url_options[:host]
    bridge_link    = "#{bridge_app_url}/cm_admin/cm_support_tickets/#{commentable.id}"
    email_base     = {
      subject: subject,
      partial_file_path: 'cm_admin/mailers/cm_comment/created_notification',
      partial_locals: { comment: self },
      button_text: 'View Comments'
    }

    if skip_bridge_sync
      CmAdmin.send_email(**email_base, to: commentable.assignees.pluck(:email).uniq, button_link: bridge_link)
    else
      platform_link = "#{commentable.cm_admin_installation.project_url}/cm_admin/cm_support_tickets/#{commentable.platform_ticket_id}"
      CmAdmin.send_email(**email_base, to: [commentable.created_by_email], button_link: platform_link)

      other_assignees = commentable.assignees.pluck(:email).uniq - [Current.user.email]
      CmAdmin.send_email(**email_base, to: other_assignees, button_link: bridge_link) if other_assignees.any?
    end
  end
end
