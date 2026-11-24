module CmAdmin
  module OmniChannel
    class InboxController < BaseController
      def show
      end

      def new_message
        @draft = CtMessageDraft.find_by(user: Current.user,
          channel: params[:channel].presence || :email, conversation: nil)
      end
    end
  end
end
