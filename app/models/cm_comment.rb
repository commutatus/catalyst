class CmComment < ApplicationRecord
  has_paper_trail

  has_rich_text :content

  include CmAdmin::CmComment

  belongs_to :commenter, polymorphic: true
  belongs_to :commentable, polymorphic: true

  has_many :user_mentions, as: :mentionable, dependent: :destroy, class_name: 'CmUserMention'

  validates :content, presence: true

  after_commit :create_user_mentions, on: :create

  def mentioned_records
    html_doc = Nokogiri::HTML.fragment(content.to_s)
    html_doc.css('action-text-attachment[content-type="application/vnd.actiontext.mention"]').map do |node|
      ActionText::Attachable.from_attachable_sgid(node['sgid'])
    end
  end

  def formatted_content
    html_content = content.to_s
    html_content.gsub(/href=(&quot;|")([^"&]+?)(&quot;|")/) do
      opening = Regexp.last_match(1)
      closing = Regexp.last_match(3)
      "href=#{opening}##{closing}"
    end
  end

  def cm_link
    commentable_type = commentable.class.name.underscore.pluralize
    "#{Rails.application.credentials[:be_url]}/#{CmAdmin::Engine.mount_path}/#{commentable_type}/#{commentable_id}/comments#comment-#{id}"
  end

  private

  def create_user_mentions
    return if mentioned_records.blank?

    mentioned_records.each do |record|
      ::CmUserMention.find_or_create_by!(mentioned: record, mentionable: self)
    end
  end
end
