module CmAdmin
  module Actions
    module CtBotConversations
      class Create < Actions::Base
        TITLE_LENGTH = 200

        def call
          ct_bot_conversation.ct_bot_messages.build(role: :assistant, status: :success,
            content: ::CtBotConversation.greeting)
          message = ct_bot_conversation.ct_bot_messages
            .build(ct_bot_message_attributes.merge(role: :user, status: :success))
          link_ct_bot_transcriptions(message) if ct_bot_conversation.save
          respond(html: {redirect_to: redirect_path, status: :see_other})
        end

        private

        def ct_bot_conversation
          @ct_bot_conversation ||= ct_bot_conversations.new(title:)
        end

        def redirect_path
          if ct_bot_conversation.persisted?
            cm_admin.ct_bot_conversation_path(ct_bot_conversation)
          else
            cm_admin.new_ct_bot_conversation_path
          end
        end

        def title
          title = ActionController::Base.helpers.strip_tags(ct_bot_message_attributes[:content]).to_s.squish.presence ||
            Array(ct_bot_message_attributes[:files]).map { |file| file_name_for(file) }.join(", ")
          title.truncate(TITLE_LENGTH)
        end

        def file_name_for(file)
          return file.original_filename if file.respond_to?(:original_filename)

          ActiveStorage::Blob.find_signed(file)&.filename.to_s
        rescue ActiveSupport::MessageVerifier::InvalidSignature, ActiveRecord::RecordNotFound
          file.to_s
        end
      end
    end
  end
end
