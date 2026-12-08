class Catalyst::Comment < ApplicationRecord
  self.table_name = "ct_comments"

  include BridgeSync

  has_paper_trail

  has_rich_text :content

  include Catalyst::Admin::Comment

  belongs_to :commenter, polymorphic: true, optional: true
  belongs_to :commentable, polymorphic: true

  has_many :user_mentions, as: :mentionable, dependent: :destroy, class_name: "Catalyst::UserMention"

  validates :content, presence: true

  after_commit :create_user_mentions, on: :create
  after_commit :notify_comment_created_to_creator, on: :create
  after_commit :notify_comment_created_to_assignees, on: :create
  after_commit :notify_comment_created, on: :create

  before_validation :set_defaults

  scope :by_current_user, ->(user = Current.user) { where(commenter: user) }

  def mentioned_records
    html_doc = Nokogiri::HTML.fragment(content.to_s)
    html_doc.css('action-text-attachment[content-type="application/vnd.actiontext.mention"]').map do |node|
      ActionText::Attachable.from_attachable_sgid(node["sgid"])
    end
  end

  def ct_link
    commentable_type = Catalyst::Model.route_key_for(commentable.class.name)
    "#{Rails.application.credentials[:be_url]}/#{Catalyst::Engine.mount_path}/#{commentable_type}/#{commentable_id}/comments#comment-#{id}"
  end

  private

  def create_user_mentions
    return if commentable.instance_of?(Catalyst::SupportTicket)
    return if mentioned_records.blank?

    mentioned_records.each do |record|
      ::Catalyst::UserMention.find_or_create_by!(mentioned: record, mentionable: self)
    end
  end

  def set_defaults
    self.created_by_name ||= Current.user&.ct_display_name || Current.user&.name
    self.created_by_email ||= Current.user&.email
  end

  # While sync comment from platform to bridge, notify the assignees
  # While sync, we set the skip_bridge_sync flag to true
  def notify_comment_created_to_assignees
    return unless Catalyst.bridge_platform?
    return unless commentable.instance_of?(Catalyst::SupportTicket)
    return unless skip_bridge_sync == true

    email_base, bridge_link = comment_created_notification_base
    other_assignees = commentable.assignees.pluck(:email).uniq
    Catalyst.send_email(**email_base, to: other_assignees, button_link: bridge_link) if other_assignees.any?
  end

  # While sync comment from bridge to platform, notify the creator
  def notify_comment_created_to_creator
    return if Catalyst.bridge_platform?
    return unless commentable.instance_of?(Catalyst::SupportTicket)
    return unless skip_bridge_sync == true

    email_base, bridge_link = comment_created_notification_base
    Catalyst.send_email(**email_base, to: [commentable.created_by_email], button_link: bridge_link)
  end

  def comment_created_notification_base
    subject = "💬 New Comment on Support Ticket [##{commentable.id}]"
    app_host = Rails.application.routes.default_url_options[:host]
    ticket_route_key = Catalyst::Model.route_key_for(commentable.class.name)
    ticket_link = "#{app_host}#{Catalyst::Engine.mount_path}/#{ticket_route_key}/#{commentable.id}"
    email_base = {
      subject: subject,
      partial_file_path: "catalyst/mailers/ct_comment/created_notification",
      partial_locals: {comment: self},
      button_text: "View Comments"
    }
    [email_base, ticket_link]
  end

  include Catalyst::Customisation::Comment
end
