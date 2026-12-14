module Catalyst
  module OmniChannel
    class InboxController < BaseController
      def show
      end

      def new_message
        @draft = Catalyst::MessageDraft.find_by(user: ::Current.user,
          channel: params[:channel].presence || :email, conversation: nil)
      end

      def nav_badge
        render partial: "catalyst/omni_channel/inbox/nav_unread_badge", locals: {user: ::Current.user}
      end
    end
  end
end
