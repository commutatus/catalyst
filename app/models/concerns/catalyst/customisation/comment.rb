module Catalyst
  module Customisation::Comment
    extend ActiveSupport::Concern

    included do
      def notify_comment_created
      end
    end
  end

  CommentNotifiable = Customisation::Comment
end
