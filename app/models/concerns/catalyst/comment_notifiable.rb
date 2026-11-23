module Catalyst::CommentNotifiable
  extend ActiveSupport::Concern

  included do
    def notify_comment_created
    end
  end
end
