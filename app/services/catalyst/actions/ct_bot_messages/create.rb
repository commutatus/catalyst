module Catalyst
  module Actions
    module CtBotMessages
      class Create < Actions::Base
        def call
          message = ct_bot_conversation.ct_bot_messages
            .create(ct_bot_message_attributes.merge(role: :user, status: :success))
          return respond_with_rejected_message(message, conversation: ct_bot_conversation) unless message.persisted?

          link_ct_bot_transcriptions(message)
          respond(html: {redirect_to: catalyst.ct_bot_conversation_path(ct_bot_conversation), status: :see_other})
        end
      end
    end
  end
end
