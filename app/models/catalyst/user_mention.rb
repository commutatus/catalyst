class Catalyst::UserMention < ApplicationRecord
  self.table_name = "ct_user_mentions"

  has_paper_trail

  belongs_to :mentioned, polymorphic: true
  belongs_to :mentionable, polymorphic: true

  after_create :send_email_to_mentioned_user

  # Included last: everything above is the gem's fixed implementation; host apps override the hooks by shadowing this concern's file in their app.
  include Catalyst::Customisation::UserMention
end
