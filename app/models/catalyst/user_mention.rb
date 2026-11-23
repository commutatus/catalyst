class Catalyst::UserMention < ApplicationRecord
  self.table_name = "cm_user_mentions"

  has_paper_trail

  include MentionNotifiable

  belongs_to :mentioned, polymorphic: true
  belongs_to :mentionable, polymorphic: true

  after_create :send_email_to_mentioned_user
end
