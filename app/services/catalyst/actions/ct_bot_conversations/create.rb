module Catalyst
  module Actions
    module CtBotConversations
      class Create < Actions::Base
        TITLE_LENGTH = 200

        def call
          saved = ::Catalyst::BotConversation.transaction do
            ct_bot_conversation.ct_bot_messages.build(role: :assistant, status: :success,
              content: ::Catalyst::BotConversation.greeting)
            message = ct_bot_conversation.ct_bot_messages
              .build(ct_bot_message_attributes.merge(role: :user, status: :success))
            raise ActiveRecord::Rollback unless ct_bot_conversation.save

            link_ct_bot_transcriptions(message)
            true
          end
          respond(html: {redirect_to: redirect_path(saved), status: :see_other})
        end

        private

        def ct_bot_conversation
          @ct_bot_conversation ||= Catalyst::BotAgent.create(title:, user: ::Current.user)
        end

        def redirect_path(saved)
          if saved
            catalyst.ct_bot_conversation_path(ct_bot_conversation)
          else
            catalyst.new_ct_bot_conversation_path
          end
        end

        def title
          title = ActionController::Base.helpers.strip_tags(ct_bot_message_attributes[:content]).to_s.squish.presence ||
            Array(ct_bot_message_attributes[:attachments]).map { |file| file_name_for(file) }.join(", ")
          CGI.unescapeHTML(title).truncate(TITLE_LENGTH)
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
