module CmAdmin
  module CtBotConversations
    class Create < Base
      TITLE_LENGTH = 200

      def initialize(user:, message_params:)
        super(user:)
        @transcription_ids = message_params[:ct_bot_transcription_ids]
        @message_params = message_params.except(:ct_bot_transcription_ids)
      end

      def call
        conversation.ct_bot_messages.build(role: :assistant, status: :success, content: ::CtBotConversation.greeting)
        message = conversation.ct_bot_messages.build(message_params.merge(role: :user, status: :success))
        link_transcriptions(message, @transcription_ids) if conversation.save
        conversation
      end

      private

      attr_reader :message_params

      def conversation
        @conversation ||= conversations.new(title:)
      end

      def title
        title = ActionController::Base.helpers.strip_tags(message_params[:content]).to_s.squish.presence ||
          Array(message_params[:files]).map { |file| file_name_for(file) }.join(", ")
        title.truncate(TITLE_LENGTH)
      end

      def file_name_for(file)
        CmAdmin::Utils.uploaded_file_name(file)
      end
    end
  end
end
